# Droplet Dynamics on a Superhydrophobic Surface

Automated MATLAB image-processing pipeline that tracks a water droplet bouncing on a superhydrophobic surface from high-speed video (3000 fps): boundary detection, diameters, volume, centroid trajectory and automatic bounce counting.

ME 3101 — Project 1, IIT Patna · Sudhanshu Agarwal

![Boundary positions and detected bounces](figures/07_boundaries_bounces.png)

## Results

| Quantity | Value |
|---|---|
| Frame rate / timestep | 3000 fps / 0.333 ms |
| Calibration factor | 0.0333 mm/pixel (2 mm red scale bar) |
| Substrate cutoff (auto-detected) | row 450 |
| Bounces detected | **9** over ~0.35 s |
| Projected volume | oscillates ~10–24 mm³ (axisymmetry breaks on impact) |

- Droplet flattens on impact (Dx ≫ Dy), then recovers a near-spherical shape between bounces.
- Rebound apex height decays bounce to bounce: viscous and contact-line losses each cycle.
- Many short rebounds with decaying height is the expected signature of a low-adhesion superhydrophobic surface.

## Pipeline

```
video ─▶ grayscale ─▶ calibrate (red 2 mm bar → mm/px)
      ─▶ auto-detect substrate (largest row-intensity drop)
      ─▶ per frame: Otsu threshold → invert → fill holes → crop nozzle/substrate
                    → open (disk r=3) → largest blob
      ─▶ area, bounding box, centroid, top/bottom edge, equivalent volume
      ─▶ Gaussian-smooth top edge → findpeaks (prominence 0.4 mm) → bounces
```

| | | |
|---|---|---|
| ![](figures/01_calibration.png) | ![](figures/02_boundary.png) | ![](figures/03_bounding_box.png) |
| ![](figures/04_diameters.png) | ![](figures/05_volume.png) | ![](figures/06_centroid_height.png) |

## Repository layout

```
src/droplet_dynamics.m   plain-text script (readable on GitHub, exports CSV)
src/main.mlx             original MATLAB Live Script with saved outputs
figures/                 output figures 1–7
docs/                    project report (PDF + DOCX) and presentation (PPTX)
```

## Run it

1. MATLAB with Image Processing Toolbox and Signal Processing Toolbox.
2. Put `sample.mp4` (high-speed video) and `calibration.png` (red 2 mm scale bar) in the working folder. The raw data is not included in this repo.
3. Run `src/droplet_dynamics.m`. Tunable parameters live in the `cfg` block at the top. Time series are written to `results/droplet_timeseries.csv`.

## Limitations

- Single side camera → volume assumes axisymmetry, so it is distorted while the drop spreads.
- Fixed 2 px substrate buffer clips the contact line at maximum flattening.
- Global Otsu threshold from frame 1; adaptive thresholding or active contours would sharpen high-curvature edges.

## References

- Richard, D., Clanet, C., & Quéré, D. (2002). Contact time of a bouncing drop. *Nature*, 417, 811.
- Quéré, D. (2008). Wetting and roughness. *Annu. Rev. Mater. Res.*, 38, 71–99.
- Gonzalez, R. C., & Woods, R. E. (2018). *Digital Image Processing* (4th ed.). Pearson.

## License

MIT — see [LICENSE](LICENSE).
