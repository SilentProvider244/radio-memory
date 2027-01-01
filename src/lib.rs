//! Radio Memory: hands the script to VISE and passes the setting from PengVIn's mod menu on to it.

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};

use pengvin_mod::config::ConfigId;
use pengvin_mod::events::EVENT_EXCLUDE_SELF;
use pengvin_mod::{Host, NativeMod, declare_mod};
use vise_bridge::ViseBridgeMod;

/// The script may load after us, so the setting is sent again now and then.
const RESEND_MS: u64 = 2000;

struct RadioMemory {
    host: Host,
    bridge: ViseBridgeMod,
    enabled: AtomicBool,
    missions: AtomicBool,
    stations: AtomicBool,
    since_ms: AtomicU64,
}

impl RadioMemory {
    fn send(&self) {
        let _ = self.host.events().emit(
            "vise:emit_event",
            &payload(self.enabled.load(Relaxed), self.missions.load(Relaxed), self.stations.load(Relaxed)),
            EVENT_EXCLUDE_SELF,
        );
    }
}

fn payload(enabled: bool, missions: bool, stations: bool) -> String {
    format!(r#"{{"name":"radio_memory:config","payload":{{"enabled":{enabled},"missions":{missions},"stations":{stations}}}}}"#)
}

unsafe extern "C" fn on_missions(user: usize, _: ConfigId, v: bool) {
    if user != 0 {
        let _ = catch_unwind(AssertUnwindSafe(|| {
            // SAFETY: registered with the address of the mod, which outlives its settings.
            let this = unsafe { &*(user as *const RadioMemory) };
            this.missions.store(v, Relaxed);
            this.send();
        }));
    }
}

unsafe extern "C" fn on_stations(user: usize, _: ConfigId, v: bool) {
    if user != 0 {
        let _ = catch_unwind(AssertUnwindSafe(|| {
            // SAFETY: registered with the address of the mod, which outlives its settings.
            let this = unsafe { &*(user as *const RadioMemory) };
            this.stations.store(v, Relaxed);
            this.send();
        }));
    }
}

unsafe extern "C" fn on_enabled(user: usize, _: ConfigId, v: bool) {
    if user != 0 {
        let _ = catch_unwind(AssertUnwindSafe(|| {
            // SAFETY: registered with the address of the mod, which outlives its settings.
            let this = unsafe { &*(user as *const RadioMemory) };
            this.enabled.store(v, Relaxed);
            this.send();
        }));
    }
}

impl NativeMod for RadioMemory {
    fn init(host: Host) -> Result<Self, String> {
        Ok(Self {
            host,
            bridge: ViseBridgeMod::build(host, "radio-memory", None, None, Some("scripts"), None),
            enabled: AtomicBool::new(true),
            missions: AtomicBool::new(true),
            stations: AtomicBool::new(true),
            since_ms: AtomicU64::new(RESEND_MS),
        })
    }

    fn register(&self, host: Host) -> Result<(), String> {
        let cfg = host.config();
        if let Some(id) = cfg.register_bool(
            "enabled",
            "Radio Memory",
            "The next car keeps the radio on or off, the way you left it in the last one.",
            true,
            Some(on_enabled),
            std::ptr::from_ref(self) as usize,
        ) {
            self.enabled.store(cfg.get_bool(id), Relaxed);
        }
        if let Some(id) = cfg.register_bool(
            "missions",
            "In story missions",
            "Cars you get into during a mission as well. The story keeps the songs it plays itself.",
            true,
            Some(on_missions),
            std::ptr::from_ref(self) as usize,
        ) {
            self.missions.store(cfg.get_bool(id), Relaxed);
        }
        if let Some(id) = cfg.register_bool(
            "stations",
            "The station too",
            "The next car plays the station you listened to last. Not in story missions.",
            true,
            Some(on_stations),
            std::ptr::from_ref(self) as usize,
        ) {
            self.stations.store(cfg.get_bool(id), Relaxed);
        }
        self.bridge.register_bridge();
        Ok(())
    }

    fn tick(&self, _frame: u32, dt: f64, player_ready: bool) {
        if !player_ready {
            return;
        }
        let ms = if dt.is_finite() && dt > 0.0 { (dt * 1000.0) as u64 } else { 0 };
        if self.since_ms.fetch_add(ms, Relaxed) + ms >= RESEND_MS {
            self.since_ms.store(0, Relaxed);
            self.send();
        }
    }

    fn shutdown(&self) {
        self.bridge.shutdown_bridge();
    }
}

declare_mod!(RadioMemory);

#[cfg(test)]
mod tests {
    #[test]
    fn payload_is_valid_json() {
        assert_eq!(super::payload(true, false, true), r#"{"name":"radio_memory:config","payload":{"enabled":true,"missions":false,"stations":true}}"#);
    }
}
