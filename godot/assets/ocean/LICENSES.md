# Third-Party Ocean Compute Licenses (`godot/scripts/ocean_fft/` & `godot/shaders/ocean_fft/`)

## 1. GodotOceanWaves (MIT License)

- **Upstream Repository**: `https://github.com/2Retr0/GodotOceanWaves`
- **Pinned Upstream Commit**: `a171446f8174348895aaafc426576c26261058b9`
- **Imported Scope (MIT code/compute only)**:
  - `godot/scripts/ocean_fft/render_context.gd` (adapted from `assets/render_context.gd`)
  - `godot/scripts/ocean_fft/wave_cascade_parameters.gd` (adapted from `assets/water/wave_cascade_parameters.gd`)
  - `godot/scripts/ocean_fft/wave_generator.gd` (adapted from `assets/water/wave_generator.gd` with Godot 4.7.2 Metal RD descriptor-set compatibility patch)
  - `godot/shaders/ocean_fft/{spectrum_compute,fft_butterfly,spectrum_modulate,fft_compute,transpose,fft_unpack}.glsl` (adapted from `assets/shaders/compute/*.glsl` with 16-byte `PushConstants` alignment for Godot 4.7.2 Metal RD)
- **Explicitly EXCLUDED (Not Imported)**:
  - `assets/ocean_loop.wav` (no explicit upstream license)
  - `assets/wind_loop.wav` (no explicit upstream license)
  - `assets/water/sea_spray.png` (no explicit upstream license)
  - `assets/skybox.png` (unneeded; project uses its own procedural sky)
  - `assets/water/clipmap_{high,low}.obj` (unneeded; project uses its own coastal bathymetry-coupled sea mesh)
  - `addons/imgui-godot/` (unneeded third-party demo UI)

```text
MIT License

Copyright (c) 2024 Ethan Truong

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## 2. Stockham FFT Algorithm Attribution (OTFFT — MIT License)

The Stockham auto-sort FFT implementation inside `fft_butterfly.glsl` and `fft_compute.glsl` is derived from **OTFFT** by **Takuya Okahisa**, licensed under the MIT License (as credited in `GodotOceanWaves`).
