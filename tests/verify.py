#!/usr/bin/env python3
"""Run named Godot checks on an immutable copy, keeping diagnostics local."""
import argparse
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
ENGINE = str(ROOT / "godot")
TOOLS = Path(tempfile.gettempdir())
IGNORED = {".git",".godot","evidence","docs","__pycache__","output","build",".DS_Store"}
CASES = """world/test world/test_mine_supplies world/test_mine_encounters world/test_mine_combat world/test_mine_actions world/test_mine_variants world/test_mine_stations world/test_alcoves world/test_shadow_generator world/test_shadow_field view/test_shadow view/test_grid view/test_scene view/test_walls view/test_motion tests/archive_test
craft/test craft/homecoming_test craft/arsenal_test community/test community/test_keys community/raid_test community/raid_world_test community/raid_waves_test community/raid_waves_world_test community/raid_timed_test community/raid_damage_test community/raid_timed_combat_test community/service_group_test community/service_group_keys_test community/regional_meals_test community/tavern_visual_flow_test community/refuge_supplies_test
journey/test journey/test_guidance journey/test_loop journey/test_input mark/test mark/test_bulk mark/test_folio mark/test_builds mark/test_paths
combat/test combat/advanced_test combat/arsenal_test combat/journey_test arena/test
story/test story/test_opening story/reader_test story/marcus_save_test beyond/test beyond/test_courts beyond/test_shadow beyond/test_walk
cartography/test cartography/test_help cartography/test_swipe cartography/test_cache cartography/test_false_sites cartography/test_game depths/test depths/test_walk depths/test_ui
audio/test audio/test_session title/test art/test actors/test bossart/test icons/test
tests/play_window tests/stale_hint_test tests/dungeon_direction_test tests/mine_station_input_test tests/transfer_ui_test tests/shadow_chart_test tests/shadow_encounters_test tests/shadow_research_checkpoint_test tests/survey_compaction_test tests/survey_boundaries_test tests/gear_test tests/gear_production_test tests/gear_ui_test tests/inventory_categories_test tests/category_bar_test tests/inventory_filter_ui_test tests/gear_combat_test tests/gear_legacy_test tests/touch_mobile_test tests/touch_visibility_test tests/touch_build_undo_test tests/touch_game_test tests/input_guidance_test tests/shell_responsive_test tests/shell_glass_test tests/mark_hud_test tests/touch_safe_refresh_test tests/touch_compact_test tests/shell_compact_test tests/folio_compact_test tests/audio_sliders_test tests/folio_diagram_test tests/folio_swipe_test multiplayer/test_protocol multiplayer/test_relay_edges multiplayer/test_world_protocol multiplayer/test_render_gate sync/test_planner sync/test_clients sync/test_transfer sync/test_transfer_production sync/test_transfer_bytes sync/test_web_transfer sync/test_android_transfer_ui updater/test_release updater/test_checker updater/test_download updater/test_download_file updater/test_android_installer tests/updater_ui_test""".split()
CASES += ["tests/crater_camera_test","tests/duel_motion_test","tests/npc_stride_test","tests/pilgrim_gait_test","tests/sky_depth_test","tests/street_mesh_test","tests/street_scale_test",
          "tests/northgate_life_test","tests/rail_district_test","tests/planet_landscape_test","tests/hologram_test"]
CASES += ["tests/"+area+"_test" for area in (
    "skin_motion","cloth_motion","living_face","walk_capture","food_grip","wet_path","haven_shelter",
    "smith_cycle","loft","daily_lives","stove_steam","persistent_boom","field_weight","morning_hud","haven_day")]
CASES += ["tests/approach_alignment_test","tests/interior_path_alignment_test","tests/atlas_compass_test","tests/approach_guide_test"]
SEEDS = (1927,-154,7744,3301,4050)
CASES.append("updater/test_android_installer_mock")
CASES.append("tests/updater_launch_test")
CASES.append("tests/mac_updates_test")
CASES.append("tests/title_resume_test")
CASES.append("tests/title_menu_test")
CASES.append("tests/settings_panel_test")
CASES.append("tests/settings_logic_test")
CASES.append("tests/control_bindings_test")
CASES.append("tests/play_store_updates_test")
CASES.append("tests/boot_splash_test")
CASES += ["ui/creator_test","pilgrimage3d/ground_test","pilgrimage3d/fx_test","pilgrimage3d/dungeon_test"]
CASES += ["pilgrimage3d/figure_test","pilgrimage3d/world_view_test"]
CASES.append("pilgrimage3d/hero_test")
CASES += ["tests/creator_path_test", "tests/skylight_test", "tests/ground_surface_test", "tests/building_surface_test"]
CASES += ["tests/lazy_terrain_test", "tests/briar_vote_test"]
CASES += ["tests/hub_test", "tests/lantern_route_test", "tests/lantern_pad_test",
          "tests/lantern_menu_test", "tests/transfer_history_test", "tests/commute_test",
          "tests/evenings_test", "tests/age_face_test", "tests/district_layout_test", "tests/orbit_test"]
CASES += ["tests/monster_finish_test","tests/blade_light_test"]
CASES += ["tests/arena_finish_test","tests/equipment_finish_test","tests/strike_pose_test",
          "tests/field_stroke_test","tests/aftershock_test","tests/drape_test"]
CASES += ["tests/enemy_grade_test","tests/skyline_power_test"]
CASES += ["tests/preview_safety_test","tests/companion_intent_test","tests/alien_pattern_test","tests/hearth_gift_test","tests/counter_view_test"]
CASES.append("tests/tavern_life_test")
CASES += ["tests/record_display_test","tests/shoal_test"]
CASES += ["tests/appearance_test", "tests/nutrition_test", "tests/vitals_test",
          "tests/timber_test", "tests/swimming_test", "tests/sanctuary_test",
          "tests/frontier_test", "tests/resident_lore_test", "tests/arena3d_test"]
CASES.append("tests/haven_readability_test")
CASES.append("tests/exertion_test")
CASES += ["tests/hearth_return_test","tests/briar_life_test","tests/lantern_jitter_test","tests/record_review_test"]
CASES += ["tests/crossings_test","tests/rainmarket_test","tests/rain_people_test","tests/rain_route_test",
          "tests/portrait_test","tests/canopy_test","tests/guest_relief_test","tests/sign_test","tests/visitor_test"]
CASES += ["tests/contact_test","tests/relay_board_test","tests/lan_test","tests/link_panel_test"]
CASES += ["tests/party_test","tests/academy_art_test"]
CASES += ["tests/bath_test","tests/clinic_art_test"]
CASES += ["tests/skyline_test","tests/world_tree_test","tests/beast_market_test",
          "tests/starport_test","tests/hours_palace_test","tests/clinic_test",
          "tests/wayglass_test","tests/school_test","tests/science_test","tests/couch_test",
          "tests/stance_test"]
CASES += ["tests/covenant_test","tests/household_test","tests/orchard_test","tests/pantry_test",
          "tests/stable_test","tests/waterworks_test","tests/wilds_test"]
CASES += ["tests/homelife_test","tests/seeded_towns_test","tests/attunement_test"]
CASES += ["tests/building_details_test","tests/relief_test","tests/village_work_test",
          "tests/mine_art_test","tests/haul_test","tests/tavern_stories_test",
          "tests/pack_design_test","tests/kitchen_visual_test","tests/biome_life_test"]

CASES += ["tests/guest_actions_test","tests/tavern_shift_test","tests/moon_walk_test","tests/import_continue_test"]

CASES += ["tests/joystick_isolation_test", "tests/onboarding_use_test",
          "tests/touch_priority_layout_test", "tests/objective_priority_test", "tests/well_beacon_test"]

CASES += ["tests/firewood_test", "tests/wren_post_test", "tests/companion_scout_test",
          "tests/lantern_coordination_test", "tests/transfer_choices_test", "tests/stream_pacing_test"]

CASES += ["tests/valehart_anatomy_test", "tests/beast_anatomy_test", "tests/portrait_contour_test",
          "tests/meal_material_test", "tests/coppice_test", "tests/camera_orbit_test", "tests/orbit_inputs_test"]

CASES += ["tests/meal_continuity_test","tests/rail_horizon_test","tests/horizon_test",
          "tests/well_haul_test","story/test_gate_memory"]

CASES += ["tests/masonry_test","tests/northgate_test","tests/threshold_test","tests/follow_test"]

CASES += ["tests/household_transfer_test","tests/pail_doorway_test","tests/forge_trade_test",
          "tests/smith_tool_test","tests/wound_feedback_test","tests/beam_camera_test",
          "tests/upright_resident_test","tests/first_light_test"]

CASES += ["tests/continuous_house_test","tests/farm_light_test","tests/basin_continuity_test",
          "tests/crossing_neighbors_test","tests/hand_layout_test","tests/hearth_touch_test",
          "tests/hearth_pack_test","tests/hearth_pause_test"]

CASES += ["tests/hearth_dialogue_test","tests/hearth_hud_test","tests/pail_mount_test",
          "tests/combat_logic_test","tests/economy_logic_test","tests/lore_logic_test",
          "tests/persistence_logic_test","tests/life_logic_test","tests/social_logic_test",
          "tests/world_logic_test","tests/tram_walk_test","tests/payday_test",
          "tests/weapon_appearance_test","tests/mine_slope_test","tests/mine_mouth_test"]

CASES += ["tests/hoof_contact_test","tests/flock_cast_test","tests/gallery_stride_test"]

CASES += ["tests/recovery_choice_test","tests/homeward_market_test","tests/time_cost_test",
          "tests/armor_visual_test","tests/update_clarity_test","tests/freshness_test",
          "tests/witness_test","tests/fight_coherence_test","tests/monster_gait_test",
          "tests/harvest_logic_test","tests/irrigation_test"]

def ignore(directory, names):
    return [name for name in names if name in IGNORED or (Path(directory)/name).is_symlink()
            or (Path(directory)/name/".gdignore").exists()]

def run(cmd, log, cwd, required="", seconds=200):
    start = time.monotonic()
    try:
        process = subprocess.run(cmd,cwd=cwd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                                 text=True,errors="replace",timeout=seconds)
        text = process.stdout
        code = process.returncode
    except subprocess.TimeoutExpired as ex:
        text = str(ex.stdout or "") + "\nERROR: runner timeout\n"
        code = -1
    log.write_text(text)
    issues = [v for v in text.splitlines() if re.search(r"(?:^|\s)(?:ERROR:|SCRIPT ERROR:|Parse Error:|FAIL\b|FAILED\b)",v)]
    if required and required not in text:
        issues.append("Expected marker missing: "+required)
    ok = code == 0 and not issues
    result = dict(name=log.stem, command=cmd[1:], ok=ok, exit=code, problems=issues[:8],
                  seconds=round(time.monotonic()-start,3), log=log.name)
    print("PASS" if ok else "FAIL",log.stem, result["seconds"], (" ".join(issues[:2]))[:250], flush=True)
    return result

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--full",action="store_true",help="All difficulty paths and three successive branches")
    p.add_argument("--jobs",type=int,default=2)
    p.add_argument("--only",nargs="+",help="Use IDs such as craft/test, without extensions")
    args=p.parse_args()
    (ROOT/"evidence").mkdir(exist_ok=True)
    output=Path(tempfile.mkdtemp(prefix="checks-",dir=ROOT/"evidence"))
    print("Evidence",output,flush=True)
    with tempfile.TemporaryDirectory(prefix="edilas-check-",dir=TOOLS if TOOLS.is_dir() else None) as folder:
        stage=Path(folder)/"game"
        shutil.copytree(ROOT,stage,ignore=ignore)
        (stage/"evidence").mkdir()
        (stage/"evidence"/".gdignore").touch()
        hashes={str(q.relative_to(stage)):hashlib.sha256(q.read_bytes()).hexdigest() for q in sorted(stage.rglob("*")) if q.is_file()}
        meta=dict(version=subprocess.check_output([ENGINE,"--version"],text=True).strip(), files=hashes, checks=[])
        (output/"results.json").write_text(json.dumps(meta,indent=2))
        cfg=stage/"project.godot"
        cfg.write_text(re.sub('(?m)^config/custom_user_dir_name=.*$',f'config/custom_user_dir_name="EDILAS_QA_{output.name}"',cfg.read_text()))
        pre=[ENGINE,"--headless","--path","."]
        result=run(pre+["--import"],output/"import.log",stage)
        if not result["ok"]:
            return 1
        tasks=[]
        used_logs=set()
        def add(path,extra=(),suffix="",require=""):
            cmd=pre+["--script","res://"+path+".gd"]
            if path in ["tests/onboarding_use_test","tests/joystick_isolation_test","tests/play_window","tests/stale_hint_test","tests/mine_station_input_test","tests/transfer_ui_test","tests/access","tests/touch_game_test","tests/audio_sliders_test","tests/touch_build_undo_test","journey/test_input","community/test_keys","community/service_group_keys_test","tests/shadow_research_checkpoint_test","depths/test_ui","cartography/test_game"]:
                cmd[1:1]=["--fixed-fps","60"]
            if extra:
                cmd += ["--"]+[str(a) for a in extra]
            stem=path.replace("/","-")+suffix
            unique=stem
            repeat=2
            while unique in used_logs:
                unique=f"{stem}-{repeat}"
                repeat+=1
            used_logs.add(unique)
            log=output/(unique+".log")
            tasks.append((cmd,log,stage,require))
        names=CASES.copy()
        for path in ("kitchen/test","kitchen/test_route","mark/test_glyphs","tests/access","combat/strata_test","world/test_strata","tests/continuity"):
            if (stage/(path+".gd")).is_file():
                names.append(path)
        for path in args.only or names:
            extra=[]
            if path=="tests/archive_test":
                extra=["--integrated","--depth","--stress"]
            if path=="combat/journey_test" and args.full:
                extra=["--all"]
            if path=="world/test" and not args.full:
                extra=["--quick"]
            if path in ["beyond/test_walk","depths/test_walk"]:
                extra=[0,1927,1]
            add(path,extra)
        if not args.only:
            for diff in ([0,1,2] if args.full else [1]):
                for i,seed in enumerate(SEEDS):
                    if args.full or i==0:
                        add("tests/pilgrimage",[i,seed,diff,0],f"-route{i}-d{diff}","PILGRIMAGE PASS")
            if args.full:
                for d in (0,1):
                    add("tests/pilgrimage",[0,1927,d,3],f"-cycles-d{d}","PILGRIMAGE PASS")
        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1,min(4,args.jobs))) as pool:
            checks = [pool.submit(run,*t) for t in tasks]
            for job in concurrent.futures.as_completed(checks):
                meta["checks"].append(job.result())
                (output/"results.json").write_text(json.dumps(meta,indent=2))
        failures=[ch for ch in meta["checks"] if not ch["ok"]]
        print(len(tasks),"checks,",len(failures),"failures",flush=True)
        return 1 if failures else 0

if __name__=="__main__":
    sys.exit(main())
