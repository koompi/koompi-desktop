pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtPositioning

import qs.modules.common
import qs.services

Singleton {
    id: root
    // 10 minute
    // Every fetch wakes the wifi radio, which costs more than any /proc read.
    readonly property int fetchInterval: PowerSaving.interval(Config.options.bar.weather.fetchInterval * 60 * 1000)
    readonly property string city: Config.options.bar.weather.city
    readonly property bool useUSCS: Config.options.bar.weather.useUSCS
    property bool gpsActive: Config.options.bar.weather.enableGPS

    onUseUSCSChanged: {
        root.getData();
    }
    onCityChanged: {
        root.getData();
    }

    property var location: ({
        valid: false,
        lat: 0,
        lon: 0
    })

    // what the island's weather tile shows, and nothing more
    property var data: ({
        wCode: 0,
        city: 0,
        temp: 0,
        condition: "",
        high: "",
        low: ""
    })

    function refineData(data) {
        let temp = {};
        temp.wCode = data?.current?.weatherCode || "113";
        temp.city = data?.location?.areaName[0]?.value || "City";
        temp.condition = data?.current?.weatherDesc?.[0]?.value || "";
        if (root.useUSCS) {
            temp.temp = (data?.current?.temp_F || 0) + "°F";
            temp.high = (data?.today?.maxtempF || 0) + "°F";
            temp.low = (data?.today?.mintempF || 0) + "°F";
        } else {
            temp.temp = (data?.current?.temp_C || 0) + "°C";
            temp.high = (data?.today?.maxtempC || 0) + "°C";
            temp.low = (data?.today?.mintempC || 0) + "°C";
        }
        root.data = temp;
    }

    function getData() {
        let command = "curl -s wttr.in";

        if (root.gpsActive && root.location.valid) {
            command += `/${root.location.lat},${root.location.long}`;
        } else {
            command += `/${formatCityName(root.city)}`;
        }

        // format as json
        command += "?format=j1";
        command += " | ";
        // only take the current weather, the place and today's range
        command += "jq '{current: .current_condition[0], location: .nearest_area[0], today: .weather[0] | {maxtempC, mintempC, maxtempF, mintempF}}'";
        fetcher.command[2] = command;
        fetcher.running = true;
    }

    function formatCityName(cityName) {
        return cityName.trim().split(/\s+/).join('+');
    }

    Component.onCompleted: {
        if (!root.gpsActive) return;
        console.info("[WeatherService] Starting the GPS service.");
        // The agent is what authorizes a location request, so geoclue answers
        // nothing without it. Started here rather than at login: this service
        // is the only thing that ever wanted a location, and it is itself only
        // constructed when the weather widget is enabled.
        Quickshell.execDetached([Quickshell.shellPath("scripts/start_geoclue_agent.sh")]);
        positionSource.start();
    }

    Process {
        id: fetcher
        command: ["bash", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0)
                    return;
                try {
                    const parsedData = JSON.parse(text);
                    root.refineData(parsedData);
                } catch (e) {
                    console.error(`[WeatherService] ${e.message}`);
                }
            }
        }
    }

    PositionSource {
        id: positionSource
        updateInterval: root.fetchInterval

        onPositionChanged: {
            // update the location if the given location is valid
            // if it fails getting the location, use the last valid location
            if (position.latitudeValid && position.longitudeValid) {
                root.location.lat = position.coordinate.latitude;
                root.location.long = position.coordinate.longitude;
                root.location.valid = true;
                root.getData();
                // if can't get initialized with valid location deactivate the GPS
            } else {
                root.gpsActive = root.location.valid ? true : false;
                console.error("[WeatherService] Failed to get the GPS location.");
            }
        }

        onValidityChanged: {
            if (!positionSource.valid) {
                positionSource.stop();
                root.location.valid = false;
                root.gpsActive = false;
                Quickshell.execDetached(["notify-send", Translation.tr("Weather Service"), Translation.tr("Cannot find a GPS service. Using the fallback method instead."), "-a", "Shell", "-u", "low"]);
                console.error("[WeatherService] Could not aquire a valid backend plugin.");
            }
        }
    }

    Timer {
        running: !root.gpsActive
        repeat: true
        interval: root.fetchInterval
        triggeredOnStart: !root.gpsActive
        onTriggered: root.getData()
    }
}
