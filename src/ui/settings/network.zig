const std = @import("std");
const dvui = @import("dvui");
const c = @import("../../core/c.zig");
const components = @import("../components.zig");
const i18n = @import("../../core/i18n.zig");
const state = @import("../../core/state.zig");
const theme = @import("../theme.zig");
const settings = @import("../settings.zig");
const absField = settings.absField;
const renderMusicConnection = settings.renderMusicConnection;
const sectionHeader = settings.sectionHeader;
const settingRow = settings.settingRow;

pub fn renderNetworkTab() void {
    sectionHeader(i18n.t(.net_transfers_title), i18n.t(.net_transfers_desc), 3000, @src());
    {
        const before = state.app.torrent_memory_only;
        components.toggleRow(@src(), i18n.t(.net_ram_toggle), i18n.t(.net_ram_toggle_desc), &state.app.torrent_memory_only);
        if (before != state.app.torrent_memory_only) {
            state.applyTorrentStorageIfReady();
            state.markConfigDirty();
        }
        if (state.app.torrent_memory_only) {
            settingRow(i18n.t(.net_ram_limit), 3001, @src());
            const sizes = [_]i32{ 128, 256, 512 };
            const names = [_][]const u8{ "128 MiB", "256 MiB", "512 MiB" };
            var selected: usize = 1;
            for (sizes, 0..) |size, i| {
                if (size == state.app.torrent_memory_limit_mib) selected = i;
            }
            if (components.segment(@src(), &names, selected)) |i| {
                state.app.torrent_memory_limit_mib = sizes[i];
                state.applyTorrentStorageIfReady();
                state.markConfigDirty();
            }
            dvui.labelNoFmt(@src(), i18n.t(.net_ram_note), .{}, .{ .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary) });
        }
    }

    // Download Speed Limit — short ramp via segment.
    settingRow(i18n.t(.net_speed_limit), 30, @src());
    {
        const limits = [_]i32{ 0, 1 * 1024 * 1024, 2 * 1024 * 1024, 5 * 1024 * 1024, 10 * 1024 * 1024, 20 * 1024 * 1024 };
        const limit_names = [_][]const u8{ i18n.t(.net_no_limit), "1 MB/s", "2 MB/s", "5 MB/s", "10 MB/s", "20 MB/s" };
        var sel: usize = 0;
        for (limits, 0..) |l, idx| {
            if (state.app.download_rate_limit == l) {
                sel = idx;
                break;
            }
        }
        if (components.segment(@src(), &limit_names, sel)) |clicked| {
            state.app.download_rate_limit = limits[clicked];
            c.mpv.torrent_set_download_limit(state.torrentSession(), limits[clicked]);
            state.markConfigDirty();
        }
    }

    // Transfer policy (#204): queue cap, disk guard and seeding goals.
    {
        const tp = @import("../../services/transfer_policy_pure.zig");
        settingRow(i18n.t(.net_max_active), 3101, @src());
        const ma_names = [_][]const u8{ i18n.t(.net_unlimited), "1", "2", "3", "5" };
        if (components.segment(@src(), &ma_names, tp.presetIndex(state.app.torrent_max_active, &tp.max_active_presets))) |i| {
            state.app.torrent_max_active = tp.max_active_presets[i];
            state.markConfigDirty();
        }
        settingRow(i18n.t(.net_reserve_disk), 3102, @src());
        const rv_names = [_][]const u8{ i18n.t(.net_off), "256 MB", "1 GB", "5 GB" };
        if (components.segment(@src(), &rv_names, tp.presetIndex(state.app.torrent_reserve_mb, &tp.reserve_mb_presets))) |i| {
            state.app.torrent_reserve_mb = tp.reserve_mb_presets[i];
            state.markConfigDirty();
        }
        settingRow(i18n.t(.net_seed_ratio), 3103, @src());
        const sr_names = [_][]const u8{ i18n.t(.net_never), "1.0", "1.5", "2.0" };
        if (components.segment(@src(), &sr_names, tp.presetIndex(state.app.torrent_seed_ratio_x100, &tp.seed_ratio_presets))) |i| {
            state.app.torrent_seed_ratio_x100 = tp.seed_ratio_presets[i];
            state.markConfigDirty();
        }
        settingRow(i18n.t(.net_seed_after), 3104, @src());
        const sm_names = [_][]const u8{ i18n.t(.net_never), "1 h", "6 h", "24 h" };
        if (components.segment(@src(), &sm_names, tp.presetIndex(state.app.torrent_seed_minutes, &tp.seed_minutes_presets))) |i| {
            state.app.torrent_seed_minutes = tp.seed_minutes_presets[i];
            state.markConfigDirty();
        }
    }

    const browser_supported = @import("../../services/native_browser.zig").supported;
    const browser_desc = if (browser_supported)
        (if (@import("builtin").os.tag == .linux) i18n.t(.net_browser_desc_linux) else i18n.t(.net_browser_desc_macos))
    else
        i18n.t(.net_browser_desc_fallback);
    sectionHeader(if (browser_supported) i18n.t(.net_browser_src_title) else i18n.t(.net_browser_title), browser_desc, 33, @src());
    {
        const browser = @import("../../services/browser.zig");
        const engines = [_]browser.Engine{ .camoufox, .cloakbrowser };
        const engine_names = [_][]const u8{ "Camoufox", "CloakBrowser" };
        var sel: usize = 0;
        for (engines, 0..) |e, idx| {
            if (browser.active_engine == e) {
                sel = idx;
                break;
            }
        }
        if (components.segment(@src(), &engine_names, sel)) |clicked| {
            if (browser.active_engine != engines[clicked]) {
                browser.active_engine = engines[clicked];
                state.markConfigDirty();
                // Takes effect on the next browser open — stop any running
                // bridge so it relaunches with the newly selected engine.
                browser.killBridge();
            }
        }
        // Per-engine install status + install action for the selected engine.
        {
            var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = 3301, .expand = .horizontal });
            defer row.deinit();
            dvui.labelNoFmt(@src(), if (browser.engineReady(browser.active_engine)) i18n.t(.net_installed) else i18n.t(.net_not_installed), .{}, .{
                .id_extra = 3302,
                .expand = .horizontal,
                .color_text = @import("../color_compat.zig").wrap(if (browser.engineReady(browser.active_engine)) theme.colors.success else theme.colors.text_secondary),
                .gravity_y = 0.5,
            });
            if (!browser.engineReady(browser.active_engine)) {
                if (dvui.button(@src(), i18n.t(.net_install), .{}, .{
                    .id_extra = 3303,
                    .margin = .{ .x = theme.spacing.md, .y = 0, .w = 0, .h = 0 },
                    .color_fill = @import("../color_compat.zig").wrap(theme.colors.accent),
                    .color_text = @import("../color_compat.zig").wrap(theme.colors.text_on_accent),
                    .corners = theme.dims.rad_sm,
                    .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
                })) {
                    browser.installEngine();
                }
            }
        }
        const install_state = browser.installStatus();
        if (install_state != .idle) {
            const st_txt = switch (install_state) {
                .running => i18n.t(.net_install_working),
                .failed => i18n.t(.net_install_failed),
                .done => i18n.t(.net_install_done),
                .idle => unreachable,
            };
            var inst_buf: [128]u8 = undefined;
            _ = dvui.label(@src(), "{s}", .{i18n.tf(&inst_buf, .net_last_install, &.{st_txt})}, .{ .color_text = @import("../color_compat.zig").wrap(if (install_state == .failed) theme.colors.danger else theme.colors.text_secondary) });
            if (install_state == .running) components.pollRefresh(100_000);
        }
    }

    // Proxy URL
    sectionHeader(i18n.t(.net_proxy_title), i18n.t(.net_proxy_desc), 32, @src());
    {
        var row = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
            .min_size_content = .{ .w = 0, .h = 24 },
        });
        defer row.deinit();

        var te = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.proxy_url } }, .{
            .expand = .horizontal,
            .min_size_content = .{ .w = 250, .h = 20 },
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .border = dvui.Rect.all(1),
            .corners = theme.dims.rad_sm,
        });
        const proxy_changed = te.text_changed;
        te.deinit();

        // Update proxy_url_len from null-terminated buffer
        state.app.proxy_url_len = std.mem.indexOfScalar(u8, &state.app.proxy_url, 0) orelse 0;
        // Was a write-only field: stored, persisted, and read by nothing.
        state.applyTorrentProxyIfReady();
        if (proxy_changed) state.markConfigDirty();
    }
    // ── Bypass ISP blocking (DPI) ──────────────────────────────────────────
    // Toggles a loopback proxy sidecar (zig-bypassdpi) that fragments the TLS
    // ClientHello so an ISP can't block a source by its SNI hostname.
    sectionHeader(i18n.t(.net_conn_title), i18n.t(.net_conn_desc), 34, @src());
    {
        const dpi = @import("../../services/dpi_bypass.zig");

        const before = state.app.dpi_bypass_enabled;
        components.toggleRow(@src(), i18n.t(.net_dpi_toggle), i18n.t(.net_dpi_toggle_desc), &state.app.dpi_bypass_enabled);
        if (state.app.dpi_bypass_enabled != before) {
            if (state.app.dpi_bypass_enabled) dpi.start() else dpi.stop();
            state.markConfigDirty();
        }

        // Mode selector — maps to the sidecar's --mode (sni | split:1).
        const modes = [_][]const u8{ "sni", "split:1" };
        const mode_names = [_][]const u8{ i18n.t(.net_dpi_mode_sni), i18n.t(.net_dpi_mode_split) };
        const cur_mode = if (state.app.dpi_bypass_mode_len > 0)
            state.app.dpi_bypass_mode[0..state.app.dpi_bypass_mode_len]
        else
            "sni";
        var mode_sel: usize = 0;
        for (modes, 0..) |m, idx| {
            if (std.mem.eql(u8, m, cur_mode)) {
                mode_sel = idx;
                break;
            }
        }
        if (components.segment(@src(), &mode_names, mode_sel)) |clicked| {
            const nm = modes[clicked];
            @memcpy(state.app.dpi_bypass_mode[0..nm.len], nm);
            state.app.dpi_bypass_mode_len = nm.len;
            state.markConfigDirty();
            // Restart so the new mode takes effect immediately.
            if (state.app.dpi_bypass_enabled) {
                dpi.stop();
                dpi.start();
            }
        }

        // Status line.
        var pbuf: [16]u8 = undefined;
        var sbuf: [96]u8 = undefined;
        const status = if (dpi.isRunning()) blk: {
            const pstr = std.fmt.bufPrint(&pbuf, "{d}", .{dpi.port()}) catch "?";
            break :blk i18n.tf(&sbuf, .net_dpi_running, &.{pstr});
        } else i18n.t(.net_dpi_stopped);
        _ = dvui.label(@src(), "{s}", .{status}, .{
            .id_extra = 3400,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
        });
        dvui.labelNoFmt(@src(), i18n.t(.net_dpi_note), .{}, .{
            .id_extra = 3401,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
        });
    }

    // ── Browser extraction opt-in ──
    // OFF by default (extraction_policy_pure.zig). When a scraper page is
    // blocked, retry it through the paired browser, then the anti-detect
    // engine. Same key as /api/settings `extraction_browser_opt_in`.
    {
        const before = state.app.extraction_browser_opt_in;
        components.toggleRow(
            @src(),
            i18n.t(.net_extract_toggle),
            i18n.t(.net_extract_toggle_desc),
            &state.app.extraction_browser_opt_in,
        );
        if (before != state.app.extraction_browser_opt_in) state.markConfigDirty();
    }
    if (comptime @import("../../services/source_browser.zig").supported()) {
        const before = state.app.source_browser_enabled.load(.acquire);
        var enabled = before;
        components.toggleRow(
            @src(),
            i18n.t(.net_lightpanda_toggle),
            i18n.t(.net_lightpanda_toggle_desc),
            &enabled,
        );
        if (enabled != before) {
            state.app.source_browser_enabled.store(enabled, .release);
            state.markConfigDirty();
        }
    }

    // ── ComicVine key ── (optional, free; About this series for western comics)
    settingRow(i18n.t(.net_comicvine_key), 3390, @src());
    {
        var te = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.comicvine_api_key }, .placeholder = i18n.t(.net_comicvine_ph), .password_char = "•" }, .{
            .id_extra = 3391,
            .expand = .horizontal,
            .min_size_content = .{ .w = 250, .h = 20 },
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .border = dvui.Rect.all(1),
            .corners = theme.dims.rad_sm,
        });
        const changed = te.text_changed;
        te.deinit();
        state.app.comicvine_api_key_len = std.mem.indexOfScalar(u8, &state.app.comicvine_api_key, 0) orelse state.app.comicvine_api_key.len;
        if (changed) state.markConfigDirty();
    }
    components.bodyText(@src(), if (state.app.comicvine_api_key_len > 0)
        i18n.t(.net_comicvine_set)
    else
        i18n.t(.net_comicvine_hint), theme.colors.text_secondary);

    // ── Reading server (OPDS) — Komga / Kavita / Calibre-Web / LANraragi ──
    // Mirrors the Jellyfin connection surface: catalog URL + Basic-auth creds +
    // a Test Connection button (opds.connect fetches the root feed).
    settingRow(i18n.t(.net_opds_title), 34, @src());
    dvui.labelNoFmt(@src(), i18n.t(.net_opds_desc), .{}, .{
        .id_extra = 3400,
        .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
    });
    {
        const opds = @import("../../services/opds.zig");
        // Catalog URL
        dvui.labelNoFmt(@src(), i18n.t(.net_opds_url), .{}, .{ .id_extra = 3401, .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary) });
        {
            var te = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.opds.server_url } }, .{
                .id_extra = 3402,
                .expand = .horizontal,
                .min_size_content = .{ .w = 250, .h = 20 },
                .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
                .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .border = dvui.Rect.all(1),
                .corners = theme.dims.rad_sm,
            });
            const changed = te.text_changed;
            te.deinit();
            state.app.opds.server_url_len = std.mem.indexOfScalar(u8, &state.app.opds.server_url, 0) orelse state.app.opds.server_url.len;
            if (changed) state.markConfigDirty();
        }
        // Username / Password
        {
            var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = 3403, .expand = .horizontal, .min_size_content = .{ .w = 0, .h = 26 } });
            defer row.deinit();
            var ute = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.opds.user_buf } }, .{
                .id_extra = 3404,
                .expand = .horizontal,
                .min_size_content = .{ .w = 120, .h = 20 },
                .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
                .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .border = dvui.Rect.all(1),
                .corners = theme.dims.rad_sm,
            });
            const uchanged = ute.text_changed;
            ute.deinit();
            var pte = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.opds.pass_buf }, .password_char = "•" }, .{
                .id_extra = 3405,
                .expand = .horizontal,
                .min_size_content = .{ .w = 120, .h = 20 },
                .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
                .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .border = dvui.Rect.all(1),
                .corners = theme.dims.rad_sm,
                .margin = .{ .x = theme.spacing.sm, .y = 0, .w = 0, .h = 0 },
            });
            const pchanged = pte.text_changed;
            pte.deinit();
            if (uchanged or pchanged) state.markConfigDirty();
        }
        // Test Connection + status
        {
            var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = 3406, .expand = .horizontal });
            defer row.deinit();
            const busy = state.app.opds.is_loading.load(.acquire);
            if (dvui.button(@src(), if (busy) i18n.t(.net_connecting) else i18n.t(.net_test_conn), .{}, .{
                .id_extra = 3407,
                .color_fill = @import("../color_compat.zig").wrap(theme.colors.accent),
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_on_accent),
                .corners = theme.dims.rad_sm,
                .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
            }) and !busy) {
                state.markConfigDirty();
                opds.testConnection();
            }
            const status: []const u8 = if (state.app.opds.fetch_error and state.app.opds.error_msg_len > 0)
                state.app.opds.error_msg[0..state.app.opds.error_msg_len]
            else if (state.app.opds.connected)
                i18n.t(.net_connected)
            else
                i18n.t(.net_not_connected);
            _ = dvui.label(@src(), "{s}", .{status}, .{
                .id_extra = 3408,
                .color_text = @import("../color_compat.zig").wrap(if (state.app.opds.fetch_error) theme.colors.danger else theme.colors.text_secondary),
                .gravity_y = 0.5,
                .margin = .{ .x = theme.spacing.md, .y = 0, .w = 0, .h = 0 },
            });
        }
    }

    renderMusicConnection();

    // ── Music discovery (ListenBrainz + MusicBrainz) ──
    // OFF by default. Every other music source only plays what you already
    // have; this is the only one that suggests something new. No API key —
    // ListenBrainz is keyless and its data is CC0 — but it does mean
    // outbound requests, so the user opts in explicitly.
    {
        const before = state.app.music_discovery_enabled;
        components.toggleRow(
            @src(),
            i18n.t(.net_music_disc_toggle),
            i18n.t(.net_music_disc_desc),
            &state.app.music_discovery_enabled,
        );
        if (before != state.app.music_discovery_enabled) {
            @import("../../core/config.zig").save();
            if (state.app.music_discovery_enabled) @import("../../services/music_discovery.zig").refresh();
        }
    }

    // The Live TV custom-playlist box moved to Settings → Live TV
    // (renderLiveTvTab), which ingests it into the channel catalog rather
    // than the retired public-directory override.

    renderAudiobookshelfSection();
}

/// Audiobookshelf connection section (URL / user / pass + Test Connection).
/// Mirrors the Jellyfin login form but lives in Network settings; the actual
/// login worker + persistence live in services/audiobookshelf.zig.
fn renderAudiobookshelfSection() void {
    const abs = @import("../../services/audiobookshelf.zig");

    settingRow(i18n.t(.net_abs_title), 40, @src());
    dvui.labelNoFmt(@src(), i18n.t(.net_abs_desc), .{}, .{
        .id_extra = 4000,
        .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
    });

    if (state.app.abs.connected) {
        var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = 4001, .expand = .horizontal });
        defer row.deinit();
        var conn_buf: [320]u8 = undefined;
        _ = dvui.label(@src(), "{s}", .{i18n.tf(&conn_buf, .net_connected_to, &.{state.app.abs.server_url[0..state.app.abs.server_url_len]})}, .{
            .id_extra = 4002,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
            .gravity_y = 0.5,
        });
        if (dvui.button(@src(), i18n.t(.net_disconnect), .{}, .{
            .id_extra = 4003,
            .margin = .{ .x = theme.spacing.md, .y = 0, .w = 0, .h = 0 },
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .corners = theme.dims.rad_sm,
            .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
        })) abs.disconnect();
        return;
    }

    absField(i18n.t(.net_server_url), &state.app.abs.server_url, false, 4010);
    absField(i18n.t(.net_username), &state.app.abs.login_user_buf, false, 4011);
    absField(i18n.t(.net_password), &state.app.abs.login_pass_buf, true, 4012);
    state.app.abs.server_url_len = std.mem.indexOfScalar(u8, &state.app.abs.server_url, 0) orelse state.app.abs.server_url_len;

    if (state.app.abs.login_error_len > 0) {
        _ = dvui.label(@src(), "{s}", .{state.app.abs.login_error[0..state.app.abs.login_error_len]}, .{
            .id_extra = 4013,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.danger),
        });
    }

    if (state.app.abs.is_loading.load(.acquire)) {
        dvui.labelNoFmt(@src(), i18n.t(.net_connecting), .{}, .{ .id_extra = 4014, .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary) });
    } else if (dvui.button(@src(), i18n.t(.net_test_conn), .{}, .{
        .id_extra = 4015,
        .color_fill = @import("../color_compat.zig").wrap(theme.colors.accent),
        .color_text = @import("../color_compat.zig").wrap(theme.colors.text_on_accent),
        .corners = theme.dims.rad_sm,
        .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
        .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
    })) {
        abs.authenticate();
    }
}
