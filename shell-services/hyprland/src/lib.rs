//! Hyprland's state: one persistent socket2 subscription, and socket1 queries for only
//! what each event invalidated, behind a 30 ms debounce. Nothing in this crate spawns a
//! process.
//!
//! ```no_run
//! use koompi_hyprland::HyprlandService;
//!
//! # async fn run() -> koompi_service::Result<()> {
//! let hyprland = HyprlandService::start().await?;
//! let state = hyprland.ready().await;
//! println!("{} workspaces", state.workspaces.len());
//! # Ok(())
//! # }
//! ```

pub mod binds;
pub mod event;
pub mod ipc;
pub mod model;
pub mod service;
pub mod xkb;

pub use binds::{categories_of, parse_binds, Keybind};
pub use event::{refresh_for, Event, Refresh};
pub use ipc::Ipc;
pub use model::{
    Client, HyprlandState, LayerSurface, Monitor, MonitorLayers, Workspace, WorkspaceRef,
};
pub use service::HyprlandService;
pub use xkb::{Keyboard, LayoutIndex};
