# Build a 3D cut-away view of the heat pipe and (optionally) save a timelapse.

import os
import shutil
import subprocess
import sys

from paraview.simple import *

# Settings you may want to change
REPO_DEFAULT = "/mnt/c/Users/Yug Patel/OneDrive/Desktop/MOOSE/sodium-heat-pipe-moose"
T_RANGE = (900.0, 955.0)     # fixed colour range [K] so heating is visible frame to frame
RADIAL_STRETCH = 15.0        # the pipe is 9 mm x 1 m; stretch the radius to see inside
IMAGE_SIZE = [1280, 720]
FRAME_RATE = 20

# In[File paths]
try:  # __file__ exists under pvpython, not always in the GUI's Python Shell
    REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
except NameError:
    REPO = REPO_DEFAULT
EXODUS = os.path.join(REPO, "inputs", "sodium_heat_pipe_out.e")
FRAMES = os.path.join(REPO, "results", "timelapse")

# In[Read and convert to polygon data] 
reader = OpenDataFile(EXODUS)
reader.UpdatePipelineInformation()

# In[Time steps]
scene = GetAnimationScene()
scene.UpdateAnimationUsingDataTimeSteps()
scene.PlayMode = "Snap To TimeSteps"
print(f"{len(reader.TimestepValues)} time steps, t = "
      f"{reader.TimestepValues[0]:g} to {reader.TimestepValues[-1]:g} s")
merged = MergeBlocks(Input=reader)
surface = ExtractSurface(Input=merged)

# In[MOOSE RZ: x = radius, y = axis. Rotational Extrusion spins about z so rotate the y-axis onto z first]
upright = Transform(Input=surface)
upright.Transform.Rotate = [90.0, 0.0, 0.0]

# In[Sweep 270 degrees around the axis, leaving a 90-degree wedge open for viewing]
pipe3d = RotationalExtrusion(Input=upright)
pipe3d.Resolution = 64
pipe3d.Angle = 270.0
pipe3d.Capping = 1

# In[Stretch the radius so wall, wick and vapor core are visible]
stretched = Transform(Input=pipe3d)
stretched.Transform.Scale = [RADIAL_STRETCH, RADIAL_STRETCH, 1.0]

# In[Display]
view = GetActiveViewOrCreate("RenderView")
view.ViewSize = IMAGE_SIZE
view.OrientationAxesVisibility = 0
view.Background = [1.0, 1.0, 1.0]
try:
    view.UseColorPaletteForBackground = 0
except AttributeError:
    pass

HideAll(view)
display = Show(stretched, view)
ColorBy(display, ("POINTS", "T"))

lut = GetColorTransferFunction("T")
for preset in ("Inferno", "Inferno (matplotlib)", "Black-Body Radiation", "Cool to Warm"):
    try:
        lut.ApplyPreset(preset, True)
        break
    except RuntimeError:
        continue
lut.AutomaticRescaleRangeMode = "Never"          # keep 900-955 K for every frame
lut.RescaleTransferFunction(*T_RANGE)
display.SetScalarBarVisibility(view, True)
bar = GetScalarBar(lut, view)
bar.Title = "Temperature [K]"
bar.ComponentTitle = ""
bar.TitleColor = bar.LabelColor = [0.1, 0.1, 0.1]

# Time label in the top-left corner
clock = AnnotateTime(registrationName="clock")
clock.Format = "t = {time:.1f} s"
clock_display = Show(clock, view)
clock_display.WindowLocation = "Upper Left Corner"
clock_display.FontSize = 28
clock_display.Color = [0.1, 0.1, 0.1]

# Camera: 3/4 view looking into the open wedge, evaporator (z = 0) at the bottom
view.CameraFocalPoint = [0.0, 0.0, 0.5]
view.CameraPosition = [1.4, -1.4, 0.8]
view.CameraViewUp = [0.0, 0.0, 1.0]
view.ResetCamera(False)
Render(view)

# In[Save frames if asked]
if "--save" in sys.argv:
    # Start from an empty folder so frames from an older run can't sneak in
    shutil.rmtree(FRAMES, ignore_errors=True)
    os.makedirs(FRAMES)
    SaveAnimation(os.path.join(FRAMES, "frame.png"), view,
                  ImageResolution=IMAGE_SIZE, FrameRate=FRAME_RATE)
    print(f"Frames written to {FRAMES}")

    # In[Stitch the frames into a GIF with ffmpeg]
    if shutil.which("ffmpeg") is None:
        print("ffmpeg not found: install it (conda install -c conda-forge ffmpeg) to build the GIF")
    else:
        gif = os.path.join(REPO, "results", "heat_pipe_timelapse.gif")
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error",
            "-framerate", str(FRAME_RATE),
            "-i", os.path.join(FRAMES, "frame.%04d.png"),
            "-vf", "fps=15,scale=800:-1:flags=lanczos,"
                   "split[a][b];[a]palettegen[p];[b][p]paletteuse",
            gif,
        ], check=True)
        print(f"Timelapse written to {gif} ({os.path.getsize(gif) / 1e6:.1f} MB)")
