const std = @import("std");
const dvui = @import("dvui");
const components = @import("../components.zig");
const logs = @import("../../core/logs.zig");
const state = @import("../../core/state.zig");
const i18n = @import("../../core/i18n.zig");
const theme = @import("../theme.zig");
const settings = @import("../settings.zig");
const sectionHeader = settings.sectionHeader;

// ── Live TV (IPTV) settings ──
// The catalog is fed by curated public IPTV directories (iptv-org etc.) plus an
// optional user M3U. Install/uninstall + ingest all live in services/iptv.zig;
// this tab is purely UI over that API. Custom-URL text is backed by a settings-
// local buffer prefilled once from the saved config (see below).
var livetv_url_buf: [512]u8 = std.mem.zeroes([512]u8);
var livetv_name_buf: [81]u8 = std.mem.zeroes([81]u8);
var livetv_url_prefilled: bool = false;
var livetv_edit_slot: ?usize = null;
var livetv_migrate_legacy: bool = false;
// Whether to flag the custom playlist as adult (all its channels NSFW-gated).
var livetv_adult: bool = false;
var source_config_checked: bool = false;

pub fn renderLiveTvTab() void {
    const iptv = @import("../../services/iptv.zig");
    const sources = @import("../../services/iptv_sources.zig");
    const source_config = @import("../../core/source_config.zig");

    // ── Catalog header: total channels + manual refresh ──
    sectionHeader(i18n.t(.livetv_channels_title), i18n.t(.livetv_channels_desc), 10, @src());
    {
        var row = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
            .padding = .{ .x = 0, .y = theme.spacing.sm, .w = 0, .h = theme.spacing.sm },
        });
        defer row.deinit();

        var num_buf: [16]u8 = undefined;
        const num_str = std.fmt.bufPrint(&num_buf, "{d}", .{iptv.catalogTotal()}) catch "?";
        var count_buf: [96]u8 = undefined;
        const count_str = i18n.tf(&count_buf, .livetv_channels_count, &.{num_str});
        _ = dvui.label(@src(), "{s}", .{count_str}, .{
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
            .gravity_y = 0.5,
        });
        {
            var sp = dvui.box(@src(), .{}, .{ .expand = .horizontal });
            sp.deinit();
        }
        if (iptv.isIngesting()) {
            _ = dvui.label(@src(), "{s}", .{i18n.t(.livetv_updating)}, .{
                .color_text = @import("../color_compat.zig").wrap(theme.colors.warning),
                .gravity_y = 0.5,
                .margin = .{ .x = 0, .y = 0, .w = theme.spacing.sm, .h = 0 },
            });
            components.pollRefresh(100_000);
        }
        if (dvui.button(@src(), i18n.t(.livetv_refresh_now), .{}, .{
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.accent),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_on_accent),
            .border = dvui.Rect.all(0),
            .corners = theme.dims.rad_sm,
            .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
            .gravity_y = 0.5,
        })) {
            iptv.refreshAllSources(true);
            state.showToast(i18n.t(.livetv_refreshing_toast));
        }
    }

    const previews_before = state.app.channel_previews;
    components.toggleRow(@src(), i18n.t(.livetv_previews), i18n.t(.livetv_previews_desc), &state.app.channel_previews);
    if (previews_before != state.app.channel_previews) state.markConfigDirty();

    // Hard product invariant — surfaced, never a toggle.
    _ = dvui.label(@src(), "{s}", .{i18n.t(.livetv_adult_invariant)}, .{
        .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
        .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
    });

    // ── Curated sources ── (surface French open IPTV first when UI is French)
    sectionHeader(i18n.t(.livetv_sources_title), i18n.t(.livetv_sources_desc), 20, @src());
    if (i18n.isFrench()) {
        components.bodyText(@src(), i18n.t(.livetv_fr_sources_hint), theme.colors.text_secondary);
    }
    var src_order: [sources.SOURCES.len]usize = undefined;
    var src_n: usize = 0;
    if (i18n.isFrench()) {
        for (sources.SOURCES, 0..) |s, i| {
            if (std.mem.eql(u8, s.id, "paratv-fr")) {
                src_order[src_n] = i;
                src_n += 1;
            }
        }
    }
    for (sources.SOURCES, 0..) |s, i| {
        if (i18n.isFrench() and std.mem.eql(u8, s.id, "paratv-fr")) continue;
        src_order[src_n] = i;
        src_n += 1;
    }
    for (src_order[0..src_n]) |i| {
        const s = sources.SOURCES[i];
        if (std.mem.eql(u8, s.id, sources.CUSTOM_ID)) continue; // custom handled below
        const id_base = 200 + i * 10;
        const installed = source_config.has(s.id);

        var row = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .id_extra = id_base,
            .expand = .horizontal,
            .padding = .{ .x = 0, .y = theme.spacing.sm, .w = 0, .h = theme.spacing.sm },
        });
        defer row.deinit();

        // Left column: name + a muted meta line (region · note · channels).
        {
            var col = dvui.box(@src(), .{ .dir = .vertical }, .{ .id_extra = id_base + 1, .gravity_y = 0.5 });
            defer col.deinit();

            var title_line = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = id_base + 6 });
            _ = dvui.label(@src(), "{s}", .{s.name}, .{
                .id_extra = id_base + 2,
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .gravity_y = 0.5,
            });
            if (std.mem.eql(u8, s.id, "paratv-fr")) components.statusPill("FR", .info);
            title_line.deinit();

            var nbuf: [20]u8 = undefined;
            var cbuf: [48]u8 = undefined;
            const chan_txt: []const u8 = if (installed) blk: {
                const n = std.fmt.bufPrint(&nbuf, "{d}", .{iptv.sourceChannelCount(s.id)}) catch break :blk "";
                break :blk i18n.tf(&cbuf, .livetv_ch_count_fmt, &.{n});
            } else if (s.approx > 0) blk: {
                const n = std.fmt.bufPrint(&nbuf, "{d}", .{s.approx}) catch break :blk "";
                break :blk i18n.tf(&cbuf, .livetv_ch_approx_fmt, &.{n});
            } else "";

            const region = localizedRegion(s.region);
            const note = localizedSourceNote(s.id, s.note);
            var mbuf: [256]u8 = undefined;
            const meta: []const u8 = blk: {
                if (note.len > 0 and chan_txt.len > 0)
                    break :blk std.fmt.bufPrint(&mbuf, "{s} · {s} · {s}", .{ region, note, chan_txt }) catch region;
                if (note.len > 0)
                    break :blk std.fmt.bufPrint(&mbuf, "{s} · {s}", .{ region, note }) catch region;
                if (chan_txt.len > 0)
                    break :blk std.fmt.bufPrint(&mbuf, "{s} · {s}", .{ region, chan_txt }) catch region;
                break :blk region;
            };
            _ = dvui.label(@src(), "{s}", .{meta}, .{
                .id_extra = id_base + 3,
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
                .margin = .{ .x = 0, .y = theme.spacing.xxs, .w = 0, .h = 0 },
            });
        }

        {
            var sp = dvui.box(@src(), .{}, .{ .id_extra = id_base + 4, .expand = .horizontal });
            sp.deinit();
        }

        // Right: install toggle. Accent fill = installed; neutral = off.
        if (dvui.button(@src(), if (installed) i18n.t(.livetv_on) else i18n.t(.livetv_off), .{}, .{
            .id_extra = id_base + 5,
            .color_fill = @import("../color_compat.zig").wrap(if (installed) theme.colors.accent else theme.colors.bg_elevated),
            .color_text = @import("../color_compat.zig").wrap(if (installed) theme.colors.text_on_accent else theme.colors.text_secondary),
            .border = dvui.Rect.all(0),
            .corners = theme.dims.rad_sm,
            .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
            .gravity_y = 0.5,
        })) {
            if (installed) {
                iptv.uninstallSource(s.id);
                state.showToast(i18n.t(.livetv_removed_toast));
            } else {
                iptv.installSource(s.id);
                if (source_config.has(s.id)) {
                    state.showToast(i18n.t(.livetv_enabled_toast));
                    logs.pushLog("info", "iptv", "Live TV source configured; fetching public playlist via HTTPS", false);
                } else {
                    state.showToastTyped(i18n.t(.livetv_install_err), .err);
                    logs.pushLog("error", "iptv", "Live TV source configuration write failed", true);
                }
            }
        }
    }

    // ── Custom playlist ──
    sectionHeader(i18n.t(.livetv_custom_title), i18n.t(.livetv_custom_desc), 30, @src());
    {
        var custom_id_buf: [32]u8 = undefined;
        for (0..iptv.MAX_CUSTOM_SOURCES) |slot| {
            const id = iptv.customSourceId(slot, &custom_id_buf);
            const saved_url = source_config.get(id, "url") orelse continue;
            const saved_name = source_config.get(id, "name") orelse "Custom playlist";
            var source_row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = 400 + slot, .expand = .horizontal });
            defer source_row.deinit();
            var ch_buf: [16]u8 = undefined;
            var ch_line: [128]u8 = undefined;
            const ch_str = std.fmt.bufPrint(&ch_buf, "{d}", .{iptv.sourceChannelCount(id)}) catch "0";
            _ = dvui.label(@src(), "{s}", .{i18n.tf(&ch_line, .livetv_channels_suffix, &.{ saved_name, ch_str })}, .{
                .id_extra = 420 + slot,
                .expand = .horizontal,
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
            });
            if (components.actionButton(@src(), i18n.t(.livetv_edit), .secondary, 440 + slot)) {
                @memset(&livetv_name_buf, 0);
                @memset(&livetv_url_buf, 0);
                @memcpy(livetv_name_buf[0..@min(saved_name.len, livetv_name_buf.len - 1)], saved_name[0..@min(saved_name.len, livetv_name_buf.len - 1)]);
                @memcpy(livetv_url_buf[0..@min(saved_url.len, livetv_url_buf.len - 1)], saved_url[0..@min(saved_url.len, livetv_url_buf.len - 1)]);
                livetv_adult = std.mem.eql(u8, source_config.get(id, "adult") orelse "", "1");
                livetv_edit_slot = slot;
                livetv_migrate_legacy = false;
            }
            if (components.actionButton(@src(), i18n.t(.livetv_remove), .danger, 460 + slot)) {
                _ = iptv.removeCustomSource(slot);
                if (livetv_edit_slot == slot) livetv_edit_slot = null;
                state.showToast(i18n.t(.livetv_custom_removed_toast));
                break;
            }
        }

        // Prefill the old single slot once so saving migrates it without loss.
        if (!livetv_url_prefilled) {
            if (source_config.get(sources.CUSTOM_ID, "url")) |saved| {
                const n = @min(saved.len, livetv_url_buf.len - 1);
                @memcpy(livetv_url_buf[0..n], saved[0..n]);
                const legacy_name = "Imported playlist";
                @memcpy(livetv_name_buf[0..legacy_name.len], legacy_name);
                livetv_adult = std.mem.eql(u8, source_config.get(sources.CUSTOM_ID, "adult") orelse "", "1");
                livetv_migrate_legacy = true;
            }
            livetv_url_prefilled = true;
        }

        var name_entry = dvui.textEntry(@src(), .{ .text = .{ .buffer = &livetv_name_buf }, .placeholder = i18n.t(.livetv_playlist_name) }, .{
            .id_extra = 299,
            .expand = .horizontal,
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .corners = theme.dims.rad_sm,
        });
        name_entry.deinit();

        {
            var te = dvui.textEntry(@src(), .{ .text = .{ .buffer = &livetv_url_buf }, .placeholder = "https://provider/playlist.m3u8" }, .{
                .id_extra = 300,
                .expand = .horizontal,
                .min_size_content = .{ .w = 250, .h = 20 },
                .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
                .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .border = dvui.Rect.all(1),
                .corners = theme.dims.rad_sm,
            });
            te.deinit();
        }

        if (!source_config_checked) {
            source_config_checked = true;
            if (!livetv_url_prefilled) livetv_adult = false;
        }
        // Themed on/off row (a bare dvui.checkbox paints dvui's palette).
        components.toggleRow(@src(), i18n.t(.livetv_adult_toggle), i18n.t(.livetv_adult_toggle_desc), &livetv_adult);

        var btn_row = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .id_extra = 301,
            .expand = .horizontal,
            .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
        });
        defer btn_row.deinit();

        if (dvui.button(@src(), if (livetv_edit_slot != null) i18n.t(.livetv_save_changes) else i18n.t(.livetv_add_playlist), .{}, .{
            .id_extra = 302,
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.accent),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_on_accent),
            .border = dvui.Rect.all(0),
            .corners = theme.dims.rad_sm,
            .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
        })) {
            const raw = livetv_url_buf[0 .. std.mem.indexOfScalar(u8, &livetv_url_buf, 0) orelse livetv_url_buf.len];
            const trimmed = std.mem.trim(u8, raw, " \t\r\n");
            const raw_name = livetv_name_buf[0 .. std.mem.indexOfScalar(u8, &livetv_name_buf, 0) orelse livetv_name_buf.len];
            const name = std.mem.trim(u8, raw_name, " \t\r\n");
            const slot = livetv_edit_slot orelse iptv.firstFreeCustomSlot();
            if (slot) |target| {
                if (iptv.setCustomSource(target, name, trimmed, livetv_adult)) {
                    if (livetv_migrate_legacy) iptv.setCustomUrl("", false);
                    @memset(&livetv_name_buf, 0);
                    @memset(&livetv_url_buf, 0);
                    livetv_edit_slot = null;
                    livetv_migrate_legacy = false;
                    state.showToast(i18n.t(.livetv_saved_toast));
                } else state.showToastTyped(i18n.t(.livetv_err_invalid), .err);
            } else state.showToastTyped(i18n.t(.livetv_err_full), .err);
        }
        if (dvui.button(@src(), i18n.t(.livetv_cancel), .{}, .{
            .id_extra = 303,
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
            .border = dvui.Rect.all(0),
            .corners = theme.dims.rad_sm,
            .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
            .margin = .{ .x = theme.spacing.sm, .y = 0, .w = 0, .h = 0 },
        })) {
            @memset(&livetv_url_buf, 0);
            @memset(&livetv_name_buf, 0);
            livetv_adult = false;
            livetv_edit_slot = null;
            livetv_migrate_legacy = false;
        }
    }
}

fn localizedRegion(region: []const u8) []const u8 {
    if (std.mem.eql(u8, region, "Global")) return i18n.t(.livetv_reg_global);
    if (std.mem.eql(u8, region, "Spain/Portugal")) return i18n.t(.livetv_reg_spain_pt);
    if (std.mem.eql(u8, region, "USA")) return i18n.t(.livetv_reg_usa);
    if (std.mem.eql(u8, region, "North America")) return i18n.t(.livetv_reg_na);
    if (std.mem.eql(u8, region, "Italy")) return i18n.t(.livetv_reg_italy);
    if (std.mem.eql(u8, region, "Germany")) return i18n.t(.livetv_reg_germany);
    if (std.mem.eql(u8, region, "New Zealand")) return i18n.t(.livetv_reg_nz);
    if (std.mem.eql(u8, region, "Australia")) return i18n.t(.livetv_reg_australia);
    return region;
}

fn localizedSourceNote(id: []const u8, fallback: []const u8) []const u8 {
    if (std.mem.eql(u8, id, "iptv-org-index")) return i18n.t(.livetv_note_iptv_org_index);
    if (std.mem.eql(u8, id, "free-tv")) return i18n.t(.livetv_note_free_tv);
    if (std.mem.eql(u8, id, "m3upt")) return i18n.t(.livetv_note_m3upt);
    if (std.mem.eql(u8, id, "iptv-italia")) return i18n.t(.livetv_note_iptv_italia);
    if (std.mem.eql(u8, id, "youtube-live")) return i18n.t(.livetv_note_youtube_live);
    if (std.mem.eql(u8, id, "tdtchannels")) return i18n.t(.livetv_note_tdtchannels);
    if (std.mem.eql(u8, id, "pluto-tv")) return i18n.t(.livetv_note_pluto_tv);
    if (std.mem.eql(u8, id, "samsung-tvplus")) return i18n.t(.livetv_note_samsung_tvplus);
    if (std.mem.eql(u8, id, "plex-tv")) return i18n.t(.livetv_note_plex_tv);
    if (std.mem.eql(u8, id, "roku-tv")) return i18n.t(.livetv_note_roku_tv);
    if (std.mem.eql(u8, id, "tubi-tv")) return i18n.t(.livetv_note_tubi_tv);
    if (std.mem.eql(u8, id, "xumo-tv")) return i18n.t(.livetv_note_xumo_tv);
    if (std.mem.eql(u8, id, "localnow-tv")) return i18n.t(.livetv_note_localnow_tv);
    if (std.mem.eql(u8, id, "lg-channels")) return i18n.t(.livetv_note_lg_channels);
    if (std.mem.eql(u8, id, "vizio-tv")) return i18n.t(.livetv_note_vizio_tv);
    if (std.mem.eql(u8, id, "tcl-tv")) return i18n.t(.livetv_note_tcl_tv);
    if (std.mem.eql(u8, id, "kodinerds-de")) return i18n.t(.livetv_note_kodinerds_de);
    if (std.mem.eql(u8, id, "paratv-fr")) return i18n.t(.livetv_note_paratv_fr);
    if (std.mem.eql(u8, id, "freeview-nz")) return i18n.t(.livetv_note_freeview_nz);
    if (std.mem.eql(u8, id, "freeview-au")) return i18n.t(.livetv_note_freeview_au);
    return fallback;
}

pub const shortcuts = [_][2][]const u8{
    .{ "Tab", "Toggle channel details" },
    .{ "PgUp / PgDn", "Next / previous channel" },
    .{ "0–9", "Enter channel number" },
    .{ "Enter", "Tune immediately" },
    .{ "Backspace", "Clear digits or return to last channel" },
    .{ "L", "Go live" },
};
