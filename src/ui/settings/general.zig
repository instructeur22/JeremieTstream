const std = @import("std");
const dvui = @import("dvui");
const icons = @import("icons");
const components = @import("../components.zig");
const state = @import("../../core/state.zig");
const i18n = @import("../../core/i18n.zig");
const theme = @import("../theme.zig");
const settings = @import("../settings.zig");
const sectionHeader = settings.sectionHeader;
const settingRow = settings.settingRow;

pub fn renderGeneralTab() void {
    // ── Interface ── (whitespace-separated, no card chrome)
    sectionHeader(i18n.t(.general_interface_title), i18n.t(.general_interface_desc), 10, @src());
    @import("../locale_picker.zig").render();

    settingRow(i18n.t(.general_ui_scale), 100, @src());
    {
        const scales = [_]f32{ 0.6, 0.7, 0.8, 0.9, 1.0, 1.2, 1.4, 1.6, 2.0 };
        const scale_labels = [_][]const u8{ i18n.t(.general_auto_scale), "0.6x", "0.7x", "0.8x", "0.9x", "1.0x", "1.2x", "1.4x", "1.6x", "2.0x" };
        // Index 0 = Auto; manual values are offset by one.
        var sel: usize = 0;
        if (!state.app.ui_scale_auto) {
            for (scales, 0..) |s, idx| {
                if (@abs(state.app.ui_scale - s) < 0.05) {
                    sel = idx + 1;
                    break;
                }
            }
        }
        if (components.segment(@src(), &scale_labels, sel)) |clicked| {
            if (clicked == 0) {
                state.app.ui_scale_auto = true;
                state.app.ui_scale = @import("../../core/display_info.zig").defaultScale(dvui.windowNaturalScale());
            } else {
                state.app.ui_scale_auto = false;
                state.app.ui_scale = scales[clicked - 1];
            }
            state.markConfigDirty();
        }
    }

    // Grid Layout — short ramp via segment.
    {
        const before = state.app.reduce_motion;
        components.toggleRow(@src(), i18n.t(.general_reduce_motion), i18n.t(.general_reduce_motion_desc), &state.app.reduce_motion);
        if (state.app.reduce_motion != before) {
            theme.setReducedMotion(state.app.reduce_motion);
            state.markConfigDirty();
        }
    }

    if (comptime @import("builtin").os.tag == .macos) {
        const before = state.app.unified_titlebar;
        components.toggleRow(@src(), i18n.t(.general_unified_titlebar), i18n.t(.general_unified_titlebar_desc), &state.app.unified_titlebar);
        if (state.app.unified_titlebar != before) state.markConfigDirty();
    } else if (comptime !@import("../../core/platform_pure.zig").mobile) {
        const before = state.app.custom_titlebar;
        components.toggleRow(@src(), i18n.t(.general_integrated_titlebar), i18n.t(.general_integrated_titlebar_desc), &state.app.custom_titlebar);
        if (state.app.custom_titlebar != before) state.markConfigDirty();
    }

    settingRow(i18n.t(.general_grid_layout), 11, @src());
    {
        const modes = [_]state.GridMode{ .auto, .cols_1, .cols_2, .cols_3, .cols_4 };
        const mode_names = [_][]const u8{ i18n.t(.general_auto), i18n.t(.general_col_1), i18n.t(.general_col_2), i18n.t(.general_col_3), i18n.t(.general_col_4) };
        var sel: usize = 0;
        for (modes, 0..) |m, idx| {
            if (state.app.grid_mode == m) {
                sel = idx;
                break;
            }
        }
        if (components.segment(@src(), &mode_names, sel)) |clicked| {
            state.app.grid_mode = modes[clicked];
            state.markConfigDirty();
        }
    }

    // Theme — segment of preset names (no per-preset accent swatches; one
    // accent, carried by the active segment's calm fill).
    settingRow(i18n.t(.general_theme), 1500, @src());
    {
        const presets = [_]theme.ThemePreset{ .midnight, .abyss, .phantom, .nord, .solarized, .rose, .ember };
        const preset_names = [_][]const u8{ "Midnight", "Abyss", "Phantom", "Nord", "Solarized", "Rosé", "Ember" };
        var sel: usize = 0;
        for (presets, 0..) |preset, idx| {
            if (theme.active_preset == preset) {
                sel = idx;
                break;
            }
        }
        if (components.segment(@src(), &preset_names, sel)) |clicked| {
            theme.setPreset(presets[clicked]);
            state.showToast(theme.presetName(presets[clicked]));
            state.markConfigDirty();
        }
    }

    // Audio visualiser — radio, podcasts and music have no video track, so mpv
    // synthesises one from the audio (see player/visualizer_pure.zig). Takes effect
    // on the next audio file: the filter graph is applied when mpv reports the file
    // has no video.
    settingRow(i18n.t(.general_audio_visualizer), 1501, @src());
    {
        const vis = @import("../../player/visualizer_pure.zig");
        const player = @import("../../player/player.zig");
        const styles = [_]vis.Style{ .off, .bars, .waves, .spectrum, .scope };
        // Visual labels are localized; config persists `vis.Style` enum label.
        const names = [_][]const u8{ i18n.t(.general_vis_off), i18n.t(.general_vis_bars), i18n.t(.general_vis_wave), i18n.t(.general_vis_spectrum), i18n.t(.general_vis_scope) };
        var sel: usize = 1;
        for (styles, 0..) |st, idx| {
            if (player.vis_style == st) {
                sel = idx;
                break;
            }
        }
        if (components.segment(@src(), &names, sel)) |clicked| {
            player.vis_style = styles[clicked];
            state.showToast(names[clicked]);
            state.markConfigDirty();
        }
    }

    // ── Behavior ──
    sectionHeader(i18n.t(.general_behavior_title), i18n.t(.general_behavior_desc), 12, @src());

    // Seek Sync toggle — pure bool flip, no side effects.
    {
        const before = state.app.seek_sync;
        components.toggleRow(@src(), i18n.t(.general_seek_sync), i18n.t(.general_seek_sync_desc), &state.app.seek_sync);
        if (state.app.seek_sync != before) state.markConfigDirty();
    }

    // NSFW Filter toggle — pure bool flip.
    {
        const before = state.app.nsfw_filter_enabled;
        components.toggleRow(@src(), i18n.t(.general_nsfw_filter), i18n.t(.general_nsfw_filter_desc), &state.app.nsfw_filter_enabled);
        if (state.app.nsfw_filter_enabled != before) state.markConfigDirty();
    }

    {
        const before = state.app.continue_hide_nsfw;
        components.toggleRow(@src(), i18n.t(.general_hide_nsfw_continue), i18n.t(.general_hide_nsfw_continue_desc), &state.app.continue_hide_nsfw);
        if (before != state.app.continue_hide_nsfw) state.markConfigDirty();
        const private_before = state.app.continue_private;
        components.toggleRow(@src(), i18n.t(.general_blur_continue), i18n.t(.general_blur_continue_desc), &state.app.continue_private);
        if (private_before != state.app.continue_private) state.markConfigDirty();
        const library = @import("../../services/library_store.zig");
        if (library.hiddenContinueCount() > 0 and components.actionButton(@src(), i18n.t(.general_restore_continue), .secondary, 0)) {
            library.restoreHiddenContinue();
            state.wakeUi();
        }
    }

    // Personalized suggestions (local-only) — gates the taste engine
    // (services/activity.zig): activity recording AND the Home "For You" row.
    // Everything stays on-device; "Clear taste data" drops the logged rows.
    {
        const before = state.app.taste_enabled;
        components.toggleRow(@src(), i18n.t(.general_taste_title), i18n.t(.general_taste_desc), &state.app.taste_enabled);
        if (state.app.taste_enabled != before) state.markConfigDirty();
        if (dvui.button(@src(), i18n.t(.general_clear_taste), .{}, .{
            .color_fill = @import("../color_compat.zig").wrap(theme.transparent),
            .color_fill_hover = @import("../color_compat.zig").wrap(theme.colors.bg_hover),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.accent),
            .border = dvui.Rect.all(0),
            .corners = dvui.CornerRect.all(theme.radius.sm),
            .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
        })) {
            @import("../../services/activity.zig").clearTasteData();
            state.showToast(i18n.t(.general_taste_cleared));
        }
    }

    // ── TMDB Integration ──
    sectionHeader(i18n.t(.general_tmdb_title), i18n.t(.general_tmdb_desc), 14, @src());

    settingRow(i18n.t(.general_tmdb_key), 140, @src());
    {
        var te = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.tmdb.api_key }, .placeholder = i18n.t(.general_tmdb_placeholder), .password_char = "•" }, .{
            .id_extra = 142,
            .expand = .horizontal,
            .min_size_content = .{ .w = 300, .h = 20 },
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .border = dvui.Rect.all(1),
            .corners = theme.dims.rad_sm,
        });
        const tmdb_changed = te.text_changed;
        te.deinit();
        const tmdb_was_default = state.app.tmdb.api_key_is_default;
        state.app.tmdb.api_key_len = std.mem.indexOfScalar(u8, &state.app.tmdb.api_key, 0) orelse 0;
        if (tmdb_changed) {
            // Any edit turns the field into a real user key (persisted, overrides
            // the built-in default).
            state.app.tmdb.api_key_is_default = false;
            state.markConfigDirty();
        }
        _ = dvui.label(@src(), "{s}", .{if (tmdb_was_default and !tmdb_changed)
            i18n.t(.general_tmdb_builtin)
        else
            i18n.t(.general_tmdb_hint)}, .{
            .id_extra = 143,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
            .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
        });
    }

    // ── OMDb Ratings ── (optional — adds real IMDb / RT / Metacritic scores to
    // the detail view; TMDB can't provide these. Inert until a key is set.)
    sectionHeader(i18n.t(.general_omdb_title), i18n.t(.general_omdb_desc), 15, @src());

    settingRow(i18n.t(.general_api_key), 150, @src());
    {
        const has_omdb = state.app.omdb_api_key_len > 0;
        const omdb_was_default = state.app.omdb_api_key_is_default;
        var te = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.omdb_api_key }, .placeholder = i18n.t(.general_omdb_placeholder), .password_char = "•" }, .{
            .id_extra = 152,
            .expand = .horizontal,
            .min_size_content = .{ .w = 300, .h = 20 },
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .border = dvui.Rect.all(1),
            .corners = theme.dims.rad_sm,
        });
        const omdb_changed = te.text_changed;
        te.deinit();
        state.app.omdb_api_key_len = std.mem.indexOfScalar(u8, &state.app.omdb_api_key, 0) orelse 0;
        if (omdb_changed) {
            state.app.omdb_api_key_is_default = false;
            state.markConfigDirty();
        }
        _ = dvui.label(@src(), "{s}", .{if (omdb_was_default and !omdb_changed)
            i18n.t(.general_tmdb_builtin)
        else if (has_omdb)
            i18n.t(.general_omdb_set)
        else
            i18n.t(.general_omdb_hint)}, .{
            .id_extra = 153,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
            .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
        });
    }
    // ── TheTVDB ── (fallback for anime/obscure shows when TMDB has no match or
    // incomplete seasons; user-supplied key only, stored as a secret.)
    sectionHeader(i18n.t(.general_tvdb_title), i18n.t(.general_tvdb_desc), 16, @src());
    settingRow(i18n.t(.general_api_key), 160, @src());
    {
        var te = dvui.textEntry(@src(), .{ .text = .{ .buffer = &state.app.tvdb_api_key }, .placeholder = i18n.t(.general_tvdb_placeholder), .password_char = "•" }, .{
            .id_extra = 162,
            .expand = .horizontal,
            .min_size_content = .{ .w = 300, .h = 20 },
            .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_elevated),
            .color_border = @import("../color_compat.zig").wrap(theme.colors.border_subtle),
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .border = dvui.Rect.all(1),
            .corners = theme.dims.rad_sm,
        });
        const tvdb_changed = te.text_changed;
        te.deinit();
        state.app.tvdb_api_key_len = std.mem.indexOfScalar(u8, &state.app.tvdb_api_key, 0) orelse state.app.tvdb_api_key.len;
        if (tvdb_changed) state.markConfigDirty();
        _ = dvui.label(@src(), "{s}", .{if (state.app.tvdb_api_key_len > 0)
            i18n.t(.general_tvdb_set)
        else
            i18n.t(.general_tvdb_hint)}, .{
            .id_extra = 163,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
            .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
        });
    }
    sectionHeader(i18n.t(.nav_plugins), i18n.t(.general_plugins_desc), 9, @src());
    {
        var links = dvui.flexbox(@src(), .{}, .{ .expand = .horizontal });
        defer links.deinit();
        const controls = @import("../browse_filters.zig");
        if (controls.item(@src(), .{ .id = 9001, .label = i18n.t(.general_sources), .icon = icons.tvg.lucide.plug, .presentation = .icon_label })) {
            state.app.plugin_tab = .sources;
            state.navigateToTab(.Plugins);
        }
        if (controls.item(@src(), .{ .id = 9002, .label = i18n.t(.general_content_plugins), .icon = icons.tvg.lucide.puzzle, .presentation = .icon_label })) {
            state.app.plugin_tab = .content;
            state.navigateToTab(.Plugins);
        }
    }
}
