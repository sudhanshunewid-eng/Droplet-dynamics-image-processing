%% Droplet Dynamics on a Superhydrophobic Surface — image-processing pipeline
% Plain-text version of main.mlx (same algorithm), so it diffs and renders on GitHub.
% Requires: MATLAB + Image Processing Toolbox + Signal Processing Toolbox (findpeaks).
%
% Inputs (place in the working folder, not tracked in git):
%   sample.mp4       high-speed video of the droplet (recorded at 3000 fps)
%   calibration.png  reference frame with a red 2 mm scale bar
%
% Outputs: Figures 1–7 and results/droplet_timeseries.csv

clear; clc; close all;

%% Configuration
cfg.videoFile       = 'sample.mp4';
cfg.calibFile       = 'calibration.png';
cfg.fps             = 3000;   % true acquisition rate (NOT the playback rate)
cfg.scaleBar_mm     = 2;      % physical length of the red scale bar
cfg.nozzleCutoff    = 260;    % rows above this are the needle/nozzle
cfg.substrateBuffer = 2;      % px kept clear above the detected substrate
cfg.seRadius        = 3;      % disk radius for morphological opening
cfg.smoothWindow    = 15;     % Gaussian window for bounce detection
cfg.minProminence   = 0.4;    % mm, findpeaks prominence
cfg.outDir          = 'results';

%% 1. Video loading & preallocation
assert(isfile(cfg.videoFile), 'Video "%s" not found.', cfg.videoFile);
videoObj    = VideoReader(cfg.videoFile);
vidHeight   = videoObj.Height;
vidWidth    = videoObj.Width;
totalFrames = videoObj.NumFrames;

time_sec   = (0:totalFrames-1) / cfg.fps;
grayFrames = zeros(vidHeight, vidWidth, totalFrames, 'uint8');

k = 1;
while hasFrame(videoObj)
    f = readFrame(videoObj);
    if size(f, 3) == 3, f = rgb2gray(f); end
    grayFrames(:,:,k) = f;
    k = k + 1;
end

%% 2. Spatial calibration (red 2 mm scale bar)
assert(isfile(cfg.calibFile), 'Calibration image "%s" not found.', cfg.calibFile);
refImage = imread(cfg.calibFile);
redMask  = refImage(:,:,1) > 150 & refImage(:,:,2) < 100 & refImage(:,:,3) < 100;
stats    = regionprops(redMask, 'BoundingBox', 'Area');
assert(~isempty(stats), 'No red scale bar found in calibration image.');
[~, iMax] = max([stats.Area]);
calFactor = cfg.scaleBar_mm / stats(iMax).BoundingBox(3);   % mm / pixel
fprintf('Calibration factor: %.6f mm/pixel\n', calFactor);

figure('Name', 'Figure 1: Calibration Image'); imshow(refImage);
title('Figure 1: Calibration Image');

%% 3. Automated substrate detection (largest intensity drop in lower half)
lowerStart      = round(vidHeight / 2);
rowIntensities  = mean(double(grayFrames(lowerStart:end, :, 1)), 2);
[~, dropIdx]    = min(diff(rowIntensities));
substrateCutoff = lowerStart + dropIdx - 1 - cfg.substrateBuffer;
fprintf('Substrate cutoff row: %d\n', substrateCutoff);

%% 4. Per-frame segmentation & measurement
thresh = graythresh(grayFrames(:,:,1));      % static Otsu threshold from frame 1
se     = strel('disk', cfg.seRadius);

segment = @(frame) segmentDroplet(frame, thresh, se, cfg.nozzleCutoff, substrateCutoff);

[area_mm2, x_diam_mm, y_diam_mm, volume_mm3, ...
 centroid_y_mm, top_y_mm, bottom_y_mm] = deal(zeros(1, totalFrames));

for k = 1:totalFrames
    mask = segment(grayFrames(:,:,k));
    if ~any(mask(:)), continue; end

    s    = regionprops(mask, 'BoundingBox', 'Area', 'Centroid');
    rows = find(any(mask, 2));

    area_mm2(k)      = s.Area * calFactor^2;
    x_diam_mm(k)     = s.BoundingBox(3) * calFactor;
    y_diam_mm(k)     = s.BoundingBox(4) * calFactor;
    centroid_y_mm(k) = (vidHeight - s.Centroid(2)) * calFactor;
    top_y_mm(k)      = (vidHeight - rows(1))   * calFactor;
    bottom_y_mm(k)   = (vidHeight - rows(end)) * calFactor;

    r_eq          = sqrt(s.Area / pi) * calFactor;   % axisymmetric equivalent sphere
    volume_mm3(k) = (4/3) * pi * r_eq^3;
end

%% 5. Visual verification on frame 1
mask1 = segment(grayFrames(:,:,1));
b     = bwboundaries(mask1, 'noholes');
s1    = regionprops(mask1, 'BoundingBox');

figure('Name', 'Figure 2: Detected Droplet Boundary');
imshow(grayFrames(:,:,1)); hold on;
if ~isempty(b), plot(b{1}(:,2), b{1}(:,1), 'r', 'LineWidth', 2); end
title('Figure 2: Detected Droplet Boundary'); hold off;

figure('Name', 'Figure 3: Bounding Rectangle');
imshow(grayFrames(:,:,1)); hold on;
if ~isempty(s1), rectangle('Position', s1.BoundingBox, 'EdgeColor', 'g', 'LineWidth', 2); end
title('Figure 3: Bounding Rectangle'); hold off;

%% 6. Time series & bounce detection
figure('Name', 'Figure 4: Droplet Dimensions');
plot(time_sec, x_diam_mm, 'r', time_sec, y_diam_mm, 'b', 'LineWidth', 1.5);
xlabel('Time (s)'); ylabel('Dimension (mm)'); grid on;
legend('X-diameter', 'Y-diameter'); title('Figure 4: Droplet Dimensions Over Time');

figure('Name', 'Figure 5: Droplet Volume');
plot(time_sec, volume_mm3, 'g', 'LineWidth', 1.5);
xlabel('Time (s)'); ylabel('Volume (mm^3)'); grid on;
title('Figure 5: Droplet Volume (Area Method)');

figure('Name', 'Figure 6: Centroid Height');
plot(time_sec, centroid_y_mm, 'm', 'LineWidth', 2);
xlabel('Time (s)'); ylabel('Height from bottom (mm)'); grid on;
title('Figure 6: Droplet Height vs. Time');

smooth_top = smoothdata(top_y_mm, 'gaussian', cfg.smoothWindow);
[bounce_h, bounce_i] = findpeaks(smooth_top, 'MinPeakProminence', cfg.minProminence);
bounce_t = time_sec(bounce_i);
fprintf('\n--- Results ---\nBounces detected: %d\n', numel(bounce_h));

figure('Name', 'Figure 7: Boundary Positions');
plot(time_sec, top_y_mm, 'r', time_sec, bottom_y_mm, 'b', 'LineWidth', 1.5); hold on;
plot(bounce_t, bounce_h, 'ko', 'MarkerFaceColor', 'y', 'MarkerSize', 7);
xlabel('Time (s)'); ylabel('Height from bottom (mm)'); grid on;
legend('Top boundary', 'Bottom boundary', 'Detected bounces', 'Location', 'best');
title('Figure 7: Droplet Boundary Positions vs. Time'); hold off;

%% 7. Export
if ~isfolder(cfg.outDir), mkdir(cfg.outDir); end
T = table(time_sec(:), area_mm2(:), x_diam_mm(:), y_diam_mm(:), volume_mm3(:), ...
          centroid_y_mm(:), top_y_mm(:), bottom_y_mm(:), ...
          'VariableNames', {'time_s','area_mm2','x_diam_mm','y_diam_mm', ...
                            'volume_mm3','centroid_y_mm','top_y_mm','bottom_y_mm'});
writetable(T, fullfile(cfg.outDir, 'droplet_timeseries.csv'));
fprintf('Saved %s\n', fullfile(cfg.outDir, 'droplet_timeseries.csv'));

%% Local function
function mask = segmentDroplet(frame, thresh, se, nozzleCutoff, substrateCutoff)
    bw = ~imbinarize(frame, thresh);     % droplet is dark on bright background
    bw = imfill(bw, 'holes');            % fill internal reflections
    bw(1:nozzleCutoff, :)     = false;   % remove needle
    bw(substrateCutoff:end, :) = false;  % remove substrate
    bw   = imopen(bw, se);               % cut thin bridges / noise
    mask = bwareafilt(bw, 1);            % keep largest blob = droplet
end
