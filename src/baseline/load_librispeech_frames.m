function [X, files] = load_librispeech_frames(rootDir, speakerIds, maxFiles, frameLen)
% Giữ mức âm gốc để so sánh méo không phụ thuộc chuẩn hóa từng câu.
if nargin < 2, speakerIds = []; end
if nargin < 3 || isempty(maxFiles), maxFiles = Inf; end
if nargin < 4 || isempty(frameLen), frameLen = 8; end
validateattributes(maxFiles, {'numeric'}, ...
    {'scalar','real','nonnegative','nonnan'}, mfilename, 'maxFiles');
if isfinite(maxFiles) && fix(maxFiles) ~= maxFiles
    error('load_librispeech_frames:InvalidLimit', 'maxFiles must be an integer or Inf.');
end
validateattributes(frameLen, {'numeric'}, ...
    {'scalar','integer','positive','finite'}, mfilename, 'frameLen');
frameLen = double(frameLen);
subsetDir = fullfile(rootDir, 'LibriSpeech', 'dev-clean');
if ~isfolder(subsetDir)
    error('load_librispeech_frames:MissingData', 'Directory not found: %s', subsetDir);
end
speakers = dir(subsetDir);
speakers = speakers([speakers.isdir]);
names = string({speakers.name}).';
isNumeric = ~cellfun('isempty', regexp(cellstr(names), '^\d+$', 'once'));
names = sort(names(isNumeric));
if ~isempty(speakerIds)
    if isnumeric(speakerIds)
        validateattributes(speakerIds, {'numeric'}, ...
            {'vector','integer','nonnegative','finite'}, mfilename, 'speakerIds');
    end
    requested = str2double(string(speakerIds));
    requested = requested(:);
    if any(~isfinite(requested) | requested < 0 | requested ~= fix(requested))
        error('load_librispeech_frames:InvalidSpeakers', 'speakerIds must contain numeric speaker IDs.');
    end
    names = names(ismember(str2double(names), requested));
end
files = cell(0, 1);
for speaker = 1:numel(names)
    listing = dir(fullfile(subsetDir, names(speaker), '**', '*.flac'));
    paths = arrayfun(@(entry) fullfile(entry.folder, entry.name), ...
        listing, 'UniformOutput', false);
    files = [files; paths(:)]; %#ok<AGROW>
end
files = sort(files);
files = files(1:min(numel(files), double(maxFiles)));
frameBlocks = cell(numel(files), 1);
for fileIndex = 1:numel(files)
    [audio, sampleRate] = audioread(files{fileIndex});
    if sampleRate ~= 16000
        error('load_librispeech_frames:SampleRate', ...
            'Expected 16000 Hz, got %g Hz: %s', sampleRate, files{fileIndex});
    end
    audio = mean(audio, 2);
    retainedCount = floor(numel(audio) / frameLen) * frameLen;
    % Cắt riêng từng tệp để khung không vượt ranh giới giữa hai câu nói.
    frameBlocks{fileIndex} = reshape(single(audio(1:retainedCount)), frameLen, []).';
end
if isempty(frameBlocks)
    X = zeros(0, frameLen, 'single');
else
    X = vertcat(frameBlocks{:});
end
end
