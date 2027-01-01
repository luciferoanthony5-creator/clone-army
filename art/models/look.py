"""Opens one of the .blend files to look at: blender --factory-startup --python art/models/look.py -- <file.blend>"""
import sys
import bpy


def clean():
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.data.color_attributes:
            o.hide_viewport = True  # the endless floor has no colour of its own here
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                space = area.spaces.active
                # the plain view with the models' own colours: the view with full lighting takes 2.6 GB a window
                shade = space.shading
                shade.type, shade.light, shade.color_type = "SOLID", "STUDIO", "VERTEX"
                shade.show_shadows, shade.shadow_intensity, shade.show_cavity = True, 0.25, True
                shade.background_type, shade.background_color = "VIEWPORT", (0.10, 0.30, 0.58)
                space.overlay.show_overlays = space.show_gizmo = False
                space.show_region_toolbar = space.show_region_ui = False
                space.region_3d.view_perspective = "CAMERA"
                space.region_3d.view_camera_zoom = 24
                with bpy.context.temp_override(window=window, area=area, region=next(r for r in area.regions if r.type == "WINDOW")):
                    bpy.ops.screen.screen_full_area(use_hide_panels=True)
                return


bpy.context.preferences.view.show_splash = False
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--") + 1], load_ui=False)
bpy.app.timers.register(clean, first_interval=0.5, persistent=True)
