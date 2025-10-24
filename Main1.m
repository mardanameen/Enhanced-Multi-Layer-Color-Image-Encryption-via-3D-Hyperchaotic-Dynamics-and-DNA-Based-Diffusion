% =========================================================================
% COMPLETE IMAGE ENCRYPTION/DECRYPTION SYSTEM (RGB)
% 3D Logistic Map + Fibonacci Permutation + DNA Encoding + 8x8 Blocks
% Processes R, G, B channels separately
% =========================================================================

clear; clc; close all;

% --------------------------
% 1. LOAD AND PREPARE IMAGE
% --------------------------
fprintf('Loading and preparing image...\n');
OriginalImage = imread('Image1.jpg');

if size(OriginalImage, 3) ~= 3
    error('Input image must be RGB (3 channels).');
end

figure('Name', 'Image Encryption/Decryption System (RGB)',  'Position', [0, 0, 1600, 1200]);
subplot(1,3,1);
imshow(OriginalImage);
title('Original Image');
drawnow;

% convert to double for processing
[h, w, ~] = size(OriginalImage);
imgRGB = double(OriginalImage); % h x w x 3

% --------------------------
% 2. SET ENCRYPTION PARAMETERS
% --------------------------
fprintf('Setting encryption parameters...\n');
x0 = 0.7892134;
y0 = 0.4916;
z0 = 0.6231;

r1 = 3.9; r2 = 0.2; r3 = 0.1;
r4 = 3.7; r5 = 0.15; r6 = 0.1;
r7 = 3.8; r8 = 0.18; r9 = 0.05;

blockSize = 8;

% --------------------------
% 3. DEFINE DNA RULES
% --------------------------
dnaRules = {
    {'A', 'T', 'C', 'G'}, ...
    {'A', 'C', 'G', 'T'}, ...
    {'T', 'A', 'G', 'C'}, ...
    {'G', 'A', 'T', 'C'}, ...
    {'C', 'T', 'A', 'G'}, ...
    {'G', 'C', 'A', 'T'}, ...
    {'T', 'G', 'C', 'A'}, ...
    {'C', 'G', 'T', 'A'} ...
};

% --------------------------
% 4. GENERATE 3D LOGISTIC MAP SEQUENCES (for all 3 channels)
% --------------------------
fprintf('Generating 3D logistic map sequences for 3 channels...\n');
totalPixels = h * w;
% generate sufficiently long chaotic sequence for 3 channels:
iterations = 3 * totalPixels + 1000;

X = zeros(1, iterations);
Y = zeros(1, iterations);
Z = zeros(1, iterations);

X(1) = x0; Y(1) = y0; Z(1) = z0;
for i = 2:iterations
    X(i) = r1 * X(i-1) * (1 - X(i-1)) + r2 * Y(i-1)^2 + r3 * Z(i-1)^3;
    Y(i) = r4 * Y(i-1) * (1 - Y(i-1)) + r5 * Z(i-1)^2 + r6 * X(i-1)^3;
    Z(i) = r7 * Z(i-1) * (1 - Z(i-1)) + r8 * X(i-1)^2 + r9 * Y(i-1)^3;
    X(i) = mod(X(i), 1.0);
    Y(i) = mod(Y(i), 1.0);
    Z(i) = mod(Z(i), 1.0);
end

% remove the transient part and keep the rest
X = X(1001:end);
Y = Y(1001:end);
Z = Z(1001:end);
% Now X, Y, Z have length 3*totalPixels

% --------------------------
% 5. ENCRYPTION (BLOCK-LEVEL) FOR EACH CHANNEL
% --------------------------
fprintf('Starting encryption process (8x8 blocks) for R,G,B channels...\n');

encryptedImg = zeros(h, w, 3);
encryptionParams = cell(1,3); % store per-channel block params

fibSeq = [0,1,1,2,3,5,8,13,21,34,55,89,144,233,377,610];

% for each channel, slice chaotic sequences
for ch = 1:3
    fprintf(' Encrypting channel %d...\n', ch);
    % channel-specific sequence slice (deterministic, non-overlapping)
    offset = (ch-1)*totalPixels;
    Xc = X(offset+1 : offset+totalPixels);
    Yc = Y(offset+1 : offset+totalPixels);
    Zc = Z(offset+1 : offset+totalPixels);
    
    seqIndex = 1;
    encryptedChannel = zeros(h, w);
    blockCounter = 0;
    paramsBlocks = {};
    
    % channel matrix (column-major vectorization will be consistent)
    channelMat = imgRGB(:,:,ch);
    
    for row = 1:blockSize:h
        for col = 1:blockSize:w
            rowEnd = min(row + blockSize - 1, h);
            colEnd = min(col + blockSize - 1, w);
            block = channelMat(row:rowEnd, col:colEnd);
            [bh, bw] = size(block);
            blockPixels = bh * bw;
            
            % Flatten block (column-major) to vector
            blockVec = block(:);
            
            % --- LAYER 1: Fibonacci-based permutation
            x_val = Xc(seqIndex);
            start_idx = mod(floor(x_val * 1e8), length(fibSeq)) + 1;
            multiplier = [];
            for fidx = start_idx:length(fibSeq)
                m = fibSeq(fidx);
                if gcd(m, blockPixels) == 1 && m > 0
                    multiplier = m;
                    break;
                end
            end
            if isempty(multiplier)
                multiplier = 1;
            end
            permIndices = mod((0:blockPixels-1) * multiplier, blockPixels) + 1;
            permVec = blockVec(permIndices); % permuted values
            
            % Prepare per-pixel sequences for DNA and diffusion using Xc,Yc,Zc
            rule_idx_seq = zeros(blockPixels,1);
            keyVal_seq = zeros(blockPixels,1);
            diffKey_seq = zeros(blockPixels,1);
            
            for j = 1:blockPixels
                x_val = Xc(seqIndex);
                y_val = Yc(seqIndex);
                z_val = Zc(seqIndex);
                
                rule_idx_seq(j) = mod(floor(y_val * 1e8), 8) + 1;
                keyVal_seq(j) = mod(floor(z_val * 1e8), 256);
                diffKey_seq(j) = mod(floor((x_val + y_val) * 1e8), 256);
                
                seqIndex = seqIndex + 1;
            end
            
            % --- LAYERS 2 & 3: DNA encoding + XOR + diffusion (chain inside block)
            encryptedVec = zeros(blockPixels,1);
            for j = 1:blockPixels
                currentRule = dnaRules{ rule_idx_seq(j) };
                pixelVal = permVec(j);
                
                % Pixel -> DNA (4 bases)
                pixelBin = dec2bin(uint8(pixelVal),8);
                pixelDNA = '';
                for p = 1:4
                    bits = pixelBin((p-1)*2+1:p*2);
                    switch bits
                        case '00', dnaBase = currentRule{1};
                        case '01', dnaBase = currentRule{2};
                        case '10', dnaBase = currentRule{3};
                        case '11', dnaBase = currentRule{4};
                    end
                    pixelDNA = [pixelDNA, dnaBase];
                end
                
                % Key -> DNA
                keyVal = keyVal_seq(j);
                keyBin = dec2bin(uint8(keyVal),8);
                keyDNA = '';
                for p = 1:4
                    bits = keyBin((p-1)*2+1:p*2);
                    switch bits
                        case '00', dnaBase = currentRule{1};
                        case '01', dnaBase = currentRule{2};
                        case '10', dnaBase = currentRule{3};
                        case '11', dnaBase = currentRule{4};
                    end
                    keyDNA = [keyDNA, dnaBase];
                end
                
                % DNA XOR (indexes within rule)
                resultDNA = '';
                for d = 1:4
                    idx1 = find(strcmp(currentRule, pixelDNA(d)));
                    idx2 = find(strcmp(currentRule, keyDNA(d)));
                    xorIdx = bitxor(idx1-1, idx2-1) + 1;
                    resultDNA = [resultDNA, currentRule{xorIdx}];
                end
                
                % DNA -> decimal
                resultBin = '';
                for d = 1:4
                    base = resultDNA(d);
                    idx = find(strcmp(currentRule, base));
                    switch idx
                        case 1, bits = '00';
                        case 2, bits = '01';
                        case 3, bits = '10';
                        case 4, bits = '11';
                    end
                    resultBin = [resultBin, bits];
                end
                dnaResult = bin2dec(resultBin);
                
                % Diffusion (chain)
                diffKey = diffKey_seq(j);
                if j == 1
                    encVal = bitxor(uint8(dnaResult), uint8(diffKey));
                else
                    encVal = bitxor(bitxor(uint8(dnaResult), uint8(encryptedVec(j-1))), uint8(diffKey));
                end
                encryptedVec(j) = encVal;
            end
            
            % Write encrypted block back (encryptedVec is in column-major order)
            encryptedBlock = reshape(encryptedVec, [bh, bw]);
            encryptedChannel(row:rowEnd, col:colEnd) = encryptedBlock;
            
            % Save parameters for this block
            blockCounter = blockCounter + 1;
            paramsBlocks{blockCounter} = struct( ...
                'bh', bh, 'bw', bw, 'blockPixels', blockPixels, ...
                'permIndices', permIndices, ...
                'rule_idx_seq', rule_idx_seq, ...
                'keyVal_seq', keyVal_seq, ...
                'diffKey_seq', diffKey_seq ...
            );
        end
    end
    
    encryptedImg(:,:,ch) = encryptedChannel;
    encryptionParams{ch} = paramsBlocks;
end

% Display encrypted RGB image
encryptedDisplay = uint8(encryptedImg);
subplot(1,3,2);
imshow(encryptedDisplay);
title('Encrypted Image');
drawnow;

% --------------------------
% 6. DECRYPTION (BLOCK-LEVEL) FOR EACH CHANNEL
% --------------------------
fprintf('Starting decryption process (8x8 blocks) for R,G,B channels...\n');

decryptedImg = zeros(h, w, 3);

for ch = 1:3
    fprintf(' Decrypting channel %d...\n', ch);
    % channel-specific sequence slice (same as used for encryption)
    offset = (ch-1)*totalPixels;
    Xc = X(offset+1 : offset+totalPixels);
    Yc = Y(offset+1 : offset+totalPixels);
    Zc = Z(offset+1 : offset+totalPixels);
    
    paramsBlocks = encryptionParams{ch};
    encryptedChannel = encryptedImg(:,:,ch);
    blockCounter = 0;
    seqIndex = 1; % not strictly needed for decryption since params saved, but kept
    
    for row = 1:blockSize:h
        for col = 1:blockSize:w
            rowEnd = min(row + blockSize - 1, h);
            colEnd = min(col + blockSize - 1, w);
            blockEnc = encryptedChannel(row:rowEnd, col:colEnd);
            [bh, bw] = size(blockEnc);
            blockPixels = bh * bw;
            blockEncVec = blockEnc(:);
            
            blockCounter = blockCounter + 1;
            params = paramsBlocks{blockCounter};
            permIndices = params.permIndices;
            rule_idx_seq = params.rule_idx_seq;
            keyVal_seq = params.keyVal_seq;
            diffKey_seq = params.diffKey_seq;
            
            % --- Reverse Diffusion (process from last to first inside block)
            undiffusedVec = zeros(blockPixels,1);
            for j = blockPixels:-1:1
                if j == 1
                    undiffusedVec(1) = bitxor(uint8(blockEncVec(1)), uint8(diffKey_seq(1)));
                else
                    temp = bitxor(uint8(blockEncVec(j)), uint8(diffKey_seq(j)));
                    undiffusedVec(j) = bitxor(uint8(temp), uint8(blockEncVec(j-1)));
                end
            end
            
            % --- Reverse DNA XOR (XOR is self-inverse)
            dnaRecoveredVec = zeros(blockPixels,1);
            for j = 1:blockPixels
                currentRule = dnaRules{ rule_idx_seq(j) };
                valBin = dec2bin(uint8(undiffusedVec(j)), 8);
                valDNA = '';
                for p = 1:4
                    bits = valBin((p-1)*2+1:p*2);
                    switch bits
                        case '00', dnaBase = currentRule{1};
                        case '01', dnaBase = currentRule{2};
                        case '10', dnaBase = currentRule{3};
                        case '11', dnaBase = currentRule{4};
                    end
                    valDNA = [valDNA, dnaBase];
                end
                
                keyBin = dec2bin(uint8(keyVal_seq(j)), 8);
                keyDNA = '';
                for p = 1:4
                    bits = keyBin((p-1)*2+1:p*2);
                    switch bits
                        case '00', dnaBase = currentRule{1};
                        case '01', dnaBase = currentRule{2};
                        case '10', dnaBase = currentRule{3};
                        case '11', dnaBase = currentRule{4};
                    end
                    keyDNA = [keyDNA, dnaBase];
                end
                
                resultDNA = '';
                for d = 1:4
                    idx1 = find(strcmp(currentRule, valDNA(d)));
                    idx2 = find(strcmp(currentRule, keyDNA(d)));
                    xorIdx = bitxor(idx1-1, idx2-1) + 1;
                    resultDNA = [resultDNA, currentRule{xorIdx}];
                end
                
                resultBin = '';
                for d = 1:4
                    base = resultDNA(d);
                    idx = find(strcmp(currentRule, base));
                    switch idx
                        case 1, bits = '00';
                        case 2, bits = '01';
                        case 3, bits = '10';
                        case 4, bits = '11';
                    end
                    resultBin = [resultBin, bits];
                end
                dnaResult = bin2dec(resultBin);
                dnaRecoveredVec(j) = dnaResult;
            end
            
            % --- Reverse permutation to original positions
            originalVec = zeros(blockPixels,1);
            originalVec(permIndices) = dnaRecoveredVec;
            
            % reshape and place into decrypted image channel
            recoveredBlock = reshape(originalVec, [bh, bw]);
            decryptedImg(row:rowEnd, col:colEnd, ch) = recoveredBlock;
        end
    end
end

% Display decrypted RGB image
decryptedDisplay = uint8(decryptedImg);
subplot(1,3,3);
imshow(decryptedDisplay);
title('Decrypted Image');
print('Encrypted Decrypted Image Monarch', '-dpng', '-r400');

drawnow;

% --------------------------
% 7. VERIFICATION
% --------------------------
fprintf('Calculating verification metrics for each channel and overall...\n');
mseR = immse(uint8(imgRGB(:,:,1)), decryptedDisplay(:,:,1));
mseG = immse(uint8(imgRGB(:,:,2)), decryptedDisplay(:,:,2));
mseB = immse(uint8(imgRGB(:,:,3)), decryptedDisplay(:,:,3));
mseOverall = immse(uint8(imgRGB), decryptedDisplay);

fprintf('MSE R: %.8f\n', mseR);
fprintf('MSE G: %.8f\n', mseG);
fprintf('MSE B: %.8f\n', mseB);
fprintf('MSE Overall (RGB): %.8f\n', mseOverall);

if mseOverall == 0
    fprintf('Decryption successful! Perfect reconstruction achieved.\n');
else
    fprintf('Decryption completed with errors (MSE>0).\n');
end



%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%5
%Lerawa Copy bka 
I = OriginalImage;
C = encryptedDisplay;
D = decryptedDisplay;
fprintf('Perfect recovery (all channels equal): %d\n', isequal(I, D));
fprintf('Encryption/Decryption process completed!\n');



%Plot 3D RGB
plotImage3D(I,C, 1)










%{

%%%%%%%%%%%%%%%%%%%%%%%
% =========================================================================
% COMPLETE IMAGE ENCRYPTION/DECRYPTION SYSTEM (RGB) with intermediate images
% 3D Logistic Map + Fibonacci Permutation + DNA Encoding + 8x8 Blocks
% Processes R, G, B channels separately
% Captures intermediate images at each layer
% =========================================================================
 % --------------------------
% 1. LOAD AND PREPARE IMAGE
% --------------------------
fprintf('Loading and preparing image...\n');
OriginalImage = I;

if size(OriginalImage, 3) ~= 3
    error('Input image must be RGB (3 channels).');
end

% convert to double for processing
[h, w, ~] = size(OriginalImage);
imgRGB = double(OriginalImage); % h x w x 3

% --------------------------
% 2. SET ENCRYPTION PARAMETERS
% --------------------------
fprintf('Setting encryption parameters...\n');
x0 = 0.7892134;
y0 = 0.4916;
z0 = 0.6231;

r1 = 3.9; r2 = 0.2; r3 = 0.1;
r4 = 3.7; r5 = 0.15; r6 = 0.1;
r7 = 3.8; r8 = 0.18; r9 = 0.05;

blockSize = 8;

% --------------------------
% 3. DEFINE DNA RULES
% --------------------------
dnaRules = {
    {'A', 'T', 'C', 'G'}, ...
    {'A', 'C', 'G', 'T'}, ...
    {'T', 'A', 'G', 'C'}, ...
    {'G', 'A', 'T', 'C'}, ...
    {'C', 'T', 'A', 'G'}, ...
    {'G', 'C', 'A', 'T'}, ...
    {'T', 'G', 'C', 'A'}, ...
    {'C', 'G', 'T', 'A'} ...
};

% --------------------------
% 4. GENERATE 3D LOGISTIC MAP SEQUENCES (for all 3 channels)
% --------------------------
fprintf('Generating 3D logistic map sequences for 3 channels...\n');
totalPixels = h * w;
% generate sufficiently long chaotic sequence for 3 channels:
iterations = 3 * totalPixels + 1000;

X = zeros(1, iterations);
Y = zeros(1, iterations);
Z = zeros(1, iterations);

X(1) = x0; Y(1) = y0; Z(1) = z0;
for i = 2:iterations
    X(i) = r1 * X(i-1) * (1 - X(i-1)) + r2 * Y(i-1)^2 + r3 * Z(i-1)^3;
    Y(i) = r4 * Y(i-1) * (1 - Y(i-1)) + r5 * Z(i-1)^2 + r6 * X(i-1)^3;
    Z(i) = r7 * Z(i-1) * (1 - Z(i-1)) + r8 * X(i-1)^2 + r9 * Y(i-1)^3;
    X(i) = mod(X(i), 1.0);
    Y(i) = mod(Y(i), 1.0);
    Z(i) = mod(Z(i), 1.0);
end

% remove the transient part and keep the rest
X = X(1001:end);
Y = Y(1001:end);
Z = Z(1001:end);
% Now X, Y, Z have length 3*totalPixels

% --------------------------
% 5. ENCRYPTION (BLOCK-LEVEL) FOR EACH CHANNEL with intermediate captures
% --------------------------
fprintf('Starting encryption process (8x8 blocks) for R,G,B channels...\n');

encryptedImg = zeros(h, w, 3);
% Arrays to store intermediate images for each channel
afterPermutation = zeros(h, w, 3);  % After Layer 1: Fibonacci Permutation
afterDNAXOR = zeros(h, w, 3);       % After Layer 3: DNA XOR (after encoding and XOR)
afterDiffusion = zeros(h, w, 3);    % After Layer 4: Diffusion (final encrypted block)

encryptionParams = cell(1,3); % store per-channel block params

fibSeq = [0,1,1,2,3,5,8,13,21,34,55,89,144,233,377,610];

% for each channel, slice chaotic sequences
for ch = 1:3
    fprintf(' Encrypting channel %d...\n', ch);
    % channel-specific sequence slice (deterministic, non-overlapping)
    offset = (ch-1)*totalPixels;
    Xc = X(offset+1 : offset+totalPixels);
    Yc = Y(offset+1 : offset+totalPixels);
    Zc = Z(offset+1 : offset+totalPixels);
    
    seqIndex = 1;
    encryptedChannel = zeros(h, w);
    % Initialize intermediate channels
    afterPermutation_ch = zeros(h, w);
    afterDNAXOR_ch = zeros(h, w);
    afterDiffusion_ch = zeros(h, w);
    
    blockCounter = 0;
    paramsBlocks = {};
    
    % channel matrix (column-major vectorization will be consistent)
    channelMat = imgRGB(:,:,ch);
    
    for row = 1:blockSize:h
        for col = 1:blockSize:w
            rowEnd = min(row + blockSize - 1, h);
            colEnd = min(col + blockSize - 1, w);
            block = channelMat(row:rowEnd, col:colEnd);
            [bh, bw] = size(block);
            blockPixels = bh * bw;
            
            % Flatten block (column-major) to vector
            blockVec = block(:);
            
            % --- LAYER 1: Fibonacci-based permutation
            x_val = Xc(seqIndex);
            start_idx = mod(floor(x_val * 1e8), length(fibSeq)) + 1;
            multiplier = [];
            for fidx = start_idx:length(fibSeq)
                m = fibSeq(fidx);
                if gcd(m, blockPixels) == 1 && m > 0
                    multiplier = m;
                    break;
                end
            end
            if isempty(multiplier)
                multiplier = 1;
            end
            permIndices = mod((0:blockPixels-1) * multiplier, blockPixels) + 1;
            permVec = blockVec(permIndices); % permuted values
            
            % Store the permuted block (for intermediate image)
            permutedBlock = reshape(permVec, [bh, bw]);
            afterPermutation_ch(row:rowEnd, col:colEnd) = permutedBlock;
            
            % Prepare per-pixel sequences for DNA and diffusion using Xc,Yc,Zc
            rule_idx_seq = zeros(blockPixels,1);
            keyVal_seq = zeros(blockPixels,1);
            diffKey_seq = zeros(blockPixels,1);
            
            for j = 1:blockPixels
                x_val = Xc(seqIndex);
                y_val = Yc(seqIndex);
                z_val = Zc(seqIndex);
                
                rule_idx_seq(j) = mod(floor(y_val * 1e8), 8) + 1;
                keyVal_seq(j) = mod(floor(z_val * 1e8), 256);
                diffKey_seq(j) = mod(floor((x_val + y_val) * 1e8), 256);
                
                seqIndex = seqIndex + 1;
            end
            
            % --- LAYERS 2 & 3: DNA encoding + XOR
            dnaXORVec = zeros(blockPixels,1);
            for j = 1:blockPixels
                currentRule = dnaRules{ rule_idx_seq(j) };
                pixelVal = permVec(j);
                
                % Pixel -> DNA (4 bases)
                pixelBin = dec2bin(uint8(pixelVal),8);
                pixelDNA = '';
                for p = 1:4
                    bits = pixelBin((p-1)*2+1:p*2);
                    switch bits
                        case '00', dnaBase = currentRule{1};
                        case '01', dnaBase = currentRule{2};
                        case '10', dnaBase = currentRule{3};
                        case '11', dnaBase = currentRule{4};
                    end
                    pixelDNA = [pixelDNA, dnaBase];
                end
                
                % Key -> DNA
                keyVal = keyVal_seq(j);
                keyBin = dec2bin(uint8(keyVal),8);
                keyDNA = '';
                for p = 1:4
                    bits = keyBin((p-1)*2+1:p*2);
                    switch bits
                        case '00', dnaBase = currentRule{1};
                        case '01', dnaBase = currentRule{2};
                        case '10', dnaBase = currentRule{3};
                        case '11', dnaBase = currentRule{4};
                    end
                    keyDNA = [keyDNA, dnaBase];
                end
                
                % DNA XOR (indexes within rule)
                resultDNA = '';
                for d = 1:4
                    idx1 = find(strcmp(currentRule, pixelDNA(d)));
                    idx2 = find(strcmp(currentRule, keyDNA(d)));
                    xorIdx = bitxor(idx1-1, idx2-1) + 1;
                    resultDNA = [resultDNA, currentRule{xorIdx}];
                end
                
                % DNA -> decimal
                resultBin = '';
                for d = 1:4
                    base = resultDNA(d);
                    idx = find(strcmp(currentRule, base));
                    switch idx
                        case 1, bits = '00';
                        case 2, bits = '01';
                        case 3, bits = '10';
                        case 4, bits = '11';
                    end
                    resultBin = [resultBin, bits];
                end
                dnaResult = bin2dec(resultBin);
                dnaXORVec(j) = dnaResult;
            end
            
            % Store the DNA XORed block (for intermediate image)
            dnaXORBlock = reshape(dnaXORVec, [bh, bw]);
            afterDNAXOR_ch(row:rowEnd, col:colEnd) = dnaXORBlock;
            
            % --- LAYER 4: Diffusion (chain inside block)
            encryptedVec = zeros(blockPixels,1);
            for j = 1:blockPixels
                diffKey = diffKey_seq(j);
                if j == 1
                    encVal = bitxor(uint8(dnaXORVec(j)), uint8(diffKey));
                else
                    encVal = bitxor(bitxor(uint8(dnaXORVec(j)), uint8(encryptedVec(j-1))), uint8(diffKey));
                end
                encryptedVec(j) = encVal;
            end
            
            % Store the diffused block (for intermediate image)
            diffusedBlock = reshape(encryptedVec, [bh, bw]);
            afterDiffusion_ch(row:rowEnd, col:colEnd) = diffusedBlock;
            
            % Write encrypted block back (encryptedVec is in column-major order)
            encryptedBlock = reshape(encryptedVec, [bh, bw]);
            encryptedChannel(row:rowEnd, col:colEnd) = encryptedBlock;
            
            % Save parameters for this block
            blockCounter = blockCounter + 1;
            paramsBlocks{blockCounter} = struct( ...
                'bh', bh, 'bw', bw, 'blockPixels', blockPixels, ...
                'permIndices', permIndices, ...
                'rule_idx_seq', rule_idx_seq, ...
                'keyVal_seq', keyVal_seq, ...
                'diffKey_seq', diffKey_seq ...
            );
        end
    end
    
    encryptedImg(:,:,ch) = encryptedChannel;
    encryptionParams{ch} = paramsBlocks;
    
    % Store the intermediate images for this channel
    afterPermutation(:,:,ch) = afterPermutation_ch;
    afterDNAXOR(:,:,ch) = afterDNAXOR_ch;
    afterDiffusion(:,:,ch) = afterDiffusion_ch;
end

% Convert to uint8 for display
afterPermutation = uint8(afterPermutation);
afterDNAXOR = uint8(afterDNAXOR);
afterDiffusion = uint8(afterDiffusion);
encryptedImg = uint8(encryptedImg);

% --------------------------
% 6. PLOT THE ORIGINAL AND INTERMEDIATE IMAGES
% --------------------------
figure('Name', 'Image Encryption Layers', 'Position', [0, 0, 1600, 800]);

subplot(2,3,1);
imshow(OriginalImage);
title('Original Image');

subplot(2,3,2);
imshow(afterPermutation);
title('After Fibonacci Permutation');
plotImage3D(I,afterPermutation, 201);

subplot(2,3,3);
imshow(afterDNAXOR);
title('After DNA XOR');

subplot(2,3,4);
imshow(afterDiffusion);
title('After Diffusion');
plotImage3D(afterDNAXOR,afterDiffusion, 202);

subplot(2,3,5);
imshow(encryptedImg);
title('Final Encrypted Image');
plotImage3D(encryptedImg,D, 203);

% Also plot the decrypted image to verify
% (Decryption code not shown here for brevity, but you can include it if needed)
% For now, we'll just leave this as is.

% --------------------------
% 7. SAVE THE FIGURE
% --------------------------
print('Encryption_Layers_Lena.jpg', '-dpng', '-r300');
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%}

    % Quick correctness check (should be true)
    fprintf('Perfect recovery: %d\n', isequal(I, D));
    
 
 fprintf('Lerawa');
 print_encrypted_correlation_table(C)
 fprintf('Ta Era');

    % Security analysis
    perform_security_analysis(I, C);
    print_security_tables(I, C, D);
    
    plot_encryption_analysis_figures(I, C, D);
    plot_chaotic_encryption_figures2(I, C, D);
        % Create comparison figure
    figure('Name', 'Pixel Correlation Comparison', 'Position', [0, 0, 1200, 800]);
    
    % Plot original image correlations
    plot_correlations(I, 'Original Image', 1);
    print('Plot original image correlations', '-dpng', '-r400');

    % Plot encrypted image correlations
    plot_correlations(C, 'Encrypted Image', 2);
    print('Plot encrypted image correlations', '-dpng', '-r400');

    % Add overall title
    %sgtitle('Pixel Correlation Analysis: Original vs Encrypted Image', 'FontSize', 16, 'FontWeight', 'bold');
    print('Pixel Correlation Analysis1', '-dpng', '-r400');
 

%3D histogram
% === Create figure with 4x4 subplots ===
figure('Name', '3D histogram', 'Position', [0, 0,  1600, 1200]);
I = imresize(I,[256 256]); % Resize for consistency

% --- Original image ---
subplot(2,4,1);
imshow(I);
title('Original Image (Monarch)');

% --- 3D Histogram of Original ---
subplot(2,4,2);
plot3DRGBhist(I);

title('Histogram (Original)');

% --- Encrypted image ---
subplot(2,4,3);
imshow(C);
title('Encrypted Image (Monarch)');

% --- 3D Histogram of Encrypted ---
subplot(2,4,4);
plot3DRGBhist(C);
title('Histogram (Encrypted)');
print('3D Histogram 0', '-dpng', '-r400');


figure('Name', '3D Horizonatal Diagonal Shift Image', 'Position', [0, 0, 1600, 1200]);
I = imresize(I,[256 256]); % Resize for consistency
subplot(2,4,1); imshow(I); title('Plaintext image (Monarch)');
% Plaintext correlations
plot_corr3D(I,'horizontal',2,'Horizontal Shift');
plot_corr3D(I,'vertical',3,'Vertical Shift');
plot_corr3D(I,'diagonal',4,'Diagonal Shift');

C = imresize(C,[256 256]); % Resize for consistency
subplot(2,4,5); imshow(C); title('Encrypted image (Monarch)');
% Encrypted correlations
plot_corr3D(C,'horizontal',6,'Horizontal Shift');
plot_corr3D(C,'vertical',7,'Vertical Shift');
plot_corr3D(C,'diagonal',8,'Diagonal Shift');
print('3D  Horizontal corr', '-dpng', '-r400');


 
%Variance
%%  STEP 8: HISTOGRAM VARIANCE ANALYSIS 
fprintf('\n===  VARIANCE ANALYSIS ===\n');

% Calculate histogram variance for original and encrypted images
[origVarR, origVarG, origVarB] = calculateRGBHistogramVariance(I);
[encVarR, encVarG, encVarB] = calculateRGBHistogramVariance(C);

fprintf('histogram variance for Original Image - R: %.6f, G: %.6f, B: %.6f\n', origVarR, origVarG, origVarB);
fprintf('histogram variance for Encrypted Image - R: %.6f, G: %.6f, B: %.6f\n', encVarR, encVarG, encVarB);




 
































%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% ******************** HELPER FUNCTION FOR COLORED HISTOGRAMS ********************
function coloredHistogram(data, color)
    % COLOREDHISTOGRAM - Plot histogram with colored bars
    
    % Validate and prepare data
    if isempty(data)
        text(0.5, 0.5, 'No Data', 'HorizontalAlignment', 'center');
        return;
    end
    
    % Convert to double and clamp to valid range
    data = double(data);
    data = max(0, min(255, data));
    
    % Plot histogram with colored bars
    [counts,Monarch bins] = imhist(uint8(data));
    bar(bins, counts, 'FaceColor', color, 'EdgeColor', color);
    
    % Set appropriate labels and limits
    xlim([0 255]);
    ylabel('Frequency');
    xlabel('Intensity');
end
%% ******************** HELPER FUNCTION ********************
function safeHistogramPlot(data, color)
    % SAFEHISTOGRAMPLOT - Safely plot histogram with data validation
    
    % Validate and prepare data
    if isempty(data)
        text(0.5, 0.5, 'No Data', 'HorizontalAlignment', 'center');
        return;
    end
    
    % Convert to double and clamp to valid range
    data = double(data);
    data = max(0, min(255, data));
    
    % Plot histogram
    [counts, bins] = imhist(uint8(data));
    
    % Create bar plot manually for better control
    bar(bins, counts, 'FaceColor', color, 'EdgeColor', color);
    
    % Set appropriate labels and limits
    xlim([0 255]);
    ylabel('Frequency');
    xlabel('Intensity');
end
function plot_correlations(img, title_str, row_num)
    colors = [1 0 0; 0 1 0; 0 0 1]; % Red, Green, Blue
    channels = {'Red', 'Green', 'Blue'};
    
    % Horizontal correlation
    subplot(2, 3, (row_num-1)*3 + 1);
    hold on;
    for ch = 1:3
        channel_data = img(:,:,ch);
        x = channel_data(:,1:end-1);
        y = channel_data(:,2:end);
        x = double(x(:));
        y = double(y(:));
        
        % Sample 5000 random points for visualization
        rng(0); % For reproducible results
        idx = randperm(length(x), min(5000, length(x)));
        scatter(x(idx), y(idx), 5, colors(ch,:), 'filled', 'MarkerFaceAlpha', 0.6);
        
        % Calculate correlation coefficient
        corr_val = corrcoef(x, y);
        fprintf('%s %s Horizontal: ρ = %.4f\n', title_str, channels{ch}, corr_val(1,2));
    end
    hold off;
    axis([0 255 0 255]);
    grid on;
    title(sprintf('%s - Horizontal Neighbors', title_str));
    xlabel('Pixel at (x,y)');
    ylabel('Pixel at (x+1,y)');
    if row_num == 1
        legend('Red', 'Green', 'Blue', 'Location', 'southeast');
    end
    
    % Vertical correlation
    subplot(2, 3, (row_num-1)*3 + 2);
    hold on;
    for ch = 1:3
        channel_data = img(:,:,ch);
        x = channel_data(1:end-1,:);
        y = channel_data(2:end,:);
        x = double(x(:));
        y = double(y(:));
        
        % Sample 5000 random points
        rng(0);
        idx = randperm(length(x), min(5000, length(x)));
        scatter(x(idx), y(idx), 5, colors(ch,:), 'filled', 'MarkerFaceAlpha', 0.6);
        
        % Calculate correlation coefficient
        corr_val = corrcoef(x, y);
        fprintf('%s %s Vertical: ρ = %.4f\n', title_str, channels{ch}, corr_val(1,2));
    end
    hold off;
    axis([0 255 0 255]);
    grid on;
    title(sprintf('%s - Vertical Neighbors', title_str));
    xlabel('Pixel at (x,y)');
    ylabel('Pixel at (x,y+1)');
    
    % Diagonal correlation
    subplot(2, 3, (row_num-1)*3 + 3);
    hold on;
    for ch = 1:3
        channel_data = img(:,:,ch);
        x = channel_data(1:end-1,1:end-1);
        y = channel_data(2:end,2:end);
        x = double(x(:));
        y = double(y(:));
        
        % Sample 5000 random points
        rng(0);
        idx = randperm(length(x), min(5000, length(x)));
        scatter(x(idx), y(idx), 5, colors(ch,:), 'filled', 'MarkerFaceAlpha', 0.6);
        
        % Calculate correlation coefficient
        corr_val = corrcoef(x, y);
        fprintf('%s %s Diagonal: ρ = %.4f\n', title_str, channels{ch}, corr_val(1,2));
    end
    hold off;
    axis([0 255 0 255]);
    grid on;
    title(sprintf('%s - Diagonal Neighbors', title_str));
    xlabel('Pixel at (x,y)');
    ylabel('Pixel at (x+1,y+1)');
end 

%% ================= Custom Fibonacci Map with Fixed Seeds =================
function [S, x_full, y_full] = coupled_fibonacci_map_custom(N, fib_delays, fixed_x_seeds, fixed_y_seeds)
    r_x = 3.7; r_y = 3.8; epsilon = 0.1;
    n_delays = length(fib_delays);
    max_delay = max(fib_delays);

    x = zeros(1, N + max_delay);
    y = zeros(1, N + max_delay);
    x(1:max_delay) = fixed_x_seeds(1:max_delay);
    y(1:max_delay) = fixed_y_seeds(1:max_delay);

    for n = max_delay:(N+max_delay-1)
        x_delay_sum = 0; y_delay_sum = 0;
        for d = 1:n_delays
            tau = fib_delays(d);
            x_delay_sum = x_delay_sum + x(n - tau + 1);
            y_delay_sum = y_delay_sum + y(n - tau + 1);
        end
        x(n+1) = r_x * x(n) * (1 - x_delay_sum/n_delays) + epsilon * (y(n) - x(n));
        y(n+1) = r_y * y(n) * (1 - y_delay_sum/n_delays) + epsilon * (x(n) - y(n));
    end

    x_full = x(max_delay+1:end);
    y_full = y(max_delay+1:end);

    seq = mod(x_full + y_full, 1);
    % Normalize and clip to [0,1)
    mn = min(seq); mx = max(seq);
    if mx == mn
        S = zeros(1, N);
    else
        S = (seq - mn) / (mx - mn);
        S = min(S, 1 - eps('double'));  %% FIX
    end
    S = S(1:N);
end

 
%% ================= Security Analysis =================
function perform_security_analysis(original, encrypted)
    if size(original, 3) == 3, original_gray = rgb2gray(original); else, original_gray = original; end
    if size(encrypted,  3) == 3, encrypted_gray  = rgb2gray(encrypted);  else, encrypted_gray  = encrypted;  end

    correlation_coeff = calculate_correlation(encrypted_gray);
    entropy_val = calculate_entropy(encrypted_gray);
    [npcr_val, uaci_val] = calculate_npcr_uaci(original_gray, encrypted_gray);

 

    
end

function corr_coeff = calculate_correlation(img)
    img = double(img); [rows, cols] = size(img);
    num_pixels = min(3000, rows*cols);
    rand_indices = randperm(rows*cols, num_pixels);
    [r, c] = ind2sub([rows, cols], rand_indices);
    valid = c < cols;
    current_pixels  = img(rand_indices(valid));
    neighbor_pixels = img(sub2ind([rows, cols], r(valid), c(valid)+1));
    corr_matrix = corrcoef(current_pixels, neighbor_pixels);
    corr_coeff = corr_matrix(1, 2);
end

function entropy_val = calculate_entropy(img)
    [counts, ~] = imhist(img);
    p = counts / sum(counts);
    p = p(p > 0);
    entropy_val = -sum(p .* log2(p));
end

function [npcr, uaci] = calculate_npcr_uaci(img1, img2)
    img1 = double(img1); img2 = double(img2);
    diff_pixels = sum(img1(:) ~= img2(:));
    npcr = (diff_pixels / numel(img1)) * 100;
    uaci = mean(abs(img1(:) - img2(:))) / 255 * 100;
end

%% ================= Block Processing =================
function Out = block_process(I, S, funcHandle)
    [M,N] = size(I);
    Out = zeros(M,N,'uint8');               % stay in uint8 all the way
    idx = 1;
    for r = 1:3:M
        for c = 1:3:N
            block   = double(I(r:r+2,c:c+2));
            S_block = S(idx:idx+8);         % 9 chaotic values
            idx = idx + 9;
            vec = funcHandle(block, S_block);
            Out(r:r+2,c:c+2) = reshape(vec,3,3);
        end
    end
end

%% ================= Encryption (pipeline) =================
function C = encrypt_block(R, S)
    Rv = uint8(R(:)');                      % 9 bytes
    H  = bitshift(Rv, -4);                  % high nibble 0..15
    L  = bitand(Rv, 15);                    % low  nibble 0..15

    [~, order] = sort(S);
    H_perm = H(order);

    V  = rna_encode(H_perm, S);

    % --- CRITICAL: clamp masks to their bit ranges
    kL = uint8(bitand(floor(16*S), 15));    % 0..15 (4 bits)
    d  = uint8(bitand(floor(256*S),255));   % 0..255 (8 bits)

    Lx    = bitxor(L, kL);
    Rdash = bitor(bitshift(V,4), Lx);       % merge nibbles

    C = zeros(1,9,'uint8');
    C(1) = bitxor(Rdash(1), d(1));
    for i = 2:9
        C(i) = bitxor(bitxor(Rdash(i), C(i-1)), d(i));
    end
end

%% ================= Decryption =================
function Rv = decrypt_block(C, S)
    % same masks as encryption
    d  = uint8(bitand(floor(256*S),255));

    Rdash = zeros(1,9,'uint8');
    Rdash(1) = bitxor(C(1), d(1));
    for i = 2:9
        Rdash(i) = bitxor(bitxor(C(i), C(i-1)), d(i));
    end

    V  = bitshift(Rdash, -4);               % 0..15
    Lx = bitand(Rdash, 15);                 % 0..15
    kL = uint8(bitand(floor(16*S), 15));    % 0..15
    L  = bitxor(Lx, kL);

    H_perm = rna_decode(V, S);

    [~, order] = sort(S);
    H = zeros(1,9,'uint8');
    H(order) = H_perm;                      % inverse permutation

    Rv = bitor(bitshift(H,4), L);           % 0..255
end

%% ================= RNA Encode/Decode =================
function V = rna_encode(H, S)
    V = zeros(1,9,'uint8');
    for i = 1:9
        r = uint8(bitand(floor(4*S(i)), 3));     % 0..3
        k = uint8(bitand(floor(8*S(i)), 3));     % 0..3

        b1 = bitshift(H(i),-2);                  % two 2-bit symbols
        b2 = bitand(H(i),3);
        b1 = mod(uint8(b1) + k, 4);
        b2 = mod(uint8(b2) + k, 4);
        [b1,b2] = apply_rule_encode(b1,b2,r);
        V(i) = bitor(bitshift(b1,2), b2);        % 0..15
    end
end

function H = rna_decode(V, S)
    H = zeros(1,9,'uint8');
    for i = 1:9
        r = uint8(bitand(floor(4*S(i)), 3));     % 0..3
        k = uint8(bitand(floor(8*S(i)), 3));     % 0..3

        b1 = bitshift(V(i),-2);
        b2 = bitand(V(i),3);
        [b1,b2] = apply_rule_decode(b1,b2,r);
        
        % FIX: Handle negative values properly for subtraction
        b1 = mod(double(b1) - double(k) + 4, 4);  % Add 4 before mod to avoid negatives
        b2 = mod(double(b2) - double(k) + 4, 4);
        
        H(i) = bitor(bitshift(uint8(b1),2), uint8(b2));        % 0..15 packed
    end
end

function [b1,b2] = apply_rule_encode(b1,b2,r)
    switch r
        case 0  % identity
        case 1  % 0<->3, 1<->2
            map = uint8([3 2 1 0]);
            b1 = map(double(b1)+1);
            b2 = map(double(b2)+1);
        case {2,3}  % +1 mod 4
            b1 = mod(b1+1,4);
            b2 = mod(b2+1,4);
    end
end

function [b1,b2] = apply_rule_decode(b1,b2,r)
    switch r
        case 0  % identity
        case 1  % self-inverse map
            map = uint8([3 2 1 0]);
            b1 = map(double(b1)+1);
            b2 = map(double(b2)+1);
        case {2,3}  % -1 mod 4
            b1 = mod(b1-1,4);
            b2 = mod(b2-1,4);
    end
end

function print_security_tables(original, encrypted, decrypted)
    % PRINT_SECURITY_TABLES Generate security analysis tables in MATLAB format
    % original: original color image
    % encrypted: encrypted color image  
    % decrypted: decrypted color image
    
    fprintf('%% ================= SECURITY ANALYSIS TABLES =================\n\n');
    
    % Table 1: NPCR and UACI
    print_npcr_uaci_table(original, encrypted);
    
    % Table 2: Adjacent Pixel Correlation
    print_correlation_table(original, encrypted);
    
    % Table 3: Correlation between original-encrypted and original-decrypted
    print_cross_correlation_table(original, encrypted, decrypted);
    
    % Table 4: Entropy values
    print_entropy_table(original, encrypted, decrypted);
end

function print_encrypted_correlation_table(encrypted)
    % Print only the encrypted image correlations in the format you specified
    
    channels = {'Red', 'Green', 'Blue'};
    
    fprintf('%% Table 2: Adjacent Pixel Correlation Coefficients for Original and Encrypted Images\n');
    fprintf('fprintf(''\\\\caption{Adjacent Pixel Correlation Coefficients for Original and Encrypted Images}\\\\n'');\n');
    fprintf('fprintf(''\\\\label{tab:correlations1}\\\\n'');\n');
    fprintf('fprintf(''\\\\begin{tabular}{lccccc}\\\\n'');\n');
    fprintf('fprintf(''\\\\toprule\\\\n'');\n');
    fprintf('fprintf(''\\\\textbf{Test Image} & \\\\textbf{Channel} & \\\\textbf{Horizontal} & \\\\textbf{Vertical} & \\\\textbf{Diagonal} \\\\\\\\\\\\n'');\n');
    fprintf('fprintf(''\\\\midrule\\\\n'');\n');
    
    % Only encrypted image correlations
    fprintf('fprintf(''\\\\multirow{3}{*}{\\\\makecell{Monarch\\\\\\\\\\\\scriptsize(Encrypted)}} \\\\\\n'');\n');
    for ch = 1:3
        [horiz, vert, diag] = calculate_correlations(encrypted(:,:,ch));
        fprintf('fprintf('' & %s & %.5f & %.5f & %.5f \\\\\\\\\\\\n'');\n', ...
            channels{ch}, horiz, vert, diag);
    end
    
    fprintf('fprintf(''\\\\end{tabular}\\\\n'');\n\n');
end

function print_npcr_uaci_table(original, encrypted)
    % Calculate NPCR and UACI for each channel
    channels = {'Red', 'Green', 'Blue'};
    npcr_vals = zeros(1, 3);
    uaci_vals = zeros(1, 3);
    
    fprintf('%% Table 1: Plaintext Sensitivity Analysis Results (NPCR and UACI)\n');
    fprintf('fprintf(''\\\\begin{tabular}{lccccc}\\\\n'');\n');
    fprintf('fprintf(''\\\\toprule\\\\n'');\n');
    fprintf('fprintf(''\\\\textbf{Test Image} & \\\\textbf{Channel} & \\\\textbf{NPCR (\\\\%%)} & \\\\textbf{UACI (\\\\%%)} & \\\\textbf{Avg. NPCR (\\\\%%)} & \\\\textbf{Avg. UACI (\\\\%%)} \\\\\\\\\\\\n'');\n');
    fprintf('fprintf(''\\\\midrule  \\\\\\n'');\n');
    
    for ch = 1:3
        [npcr_vals(ch), uaci_vals(ch)] = calculate_npcr_uaci(original(:,:,ch), encrypted(:,:,ch));
    end
    
    avg_npcr = mean(npcr_vals);
    avg_uaci = mean(uaci_vals);
    
    fprintf('fprintf(''    & Red & %.4f & %.4f &  &  \\\\\\\\\\\\n'');\n', npcr_vals(1), uaci_vals(1));
    fprintf('fprintf(''  {Monarch}  & Green & %.4f & %.4f & {%.4f}& {%.4f} \\\\\\\\\\\\n'');\n', ...
        npcr_vals(2), uaci_vals(2), avg_npcr, avg_uaci);
    fprintf('fprintf(''    & Blue & %.4f & %.4f & & \\\\\\\\\\\\n'');\n', npcr_vals(3), uaci_vals(3));
    fprintf('fprintf(''\\\\end{tabular}\\\\n'');\n\n');
end

function print_correlation_table(original, encrypted)
    % Calculate correlation coefficients
    channels = {'Red', 'Green', 'Blue'};
    
    fprintf('%% Table 2: Adjacent Pixel Correlation Coefficients for Original and Encrypted Images\n');
    fprintf('fprintf(''\\\\caption{Adjacent Pixel Correlation Coefficients for Original and Encrypted Images}\\\\n'');\n');
    fprintf('fprintf(''\\\\label{tab:correlations1}\\\\n'');\n');
    fprintf('fprintf(''\\\\begin{tabular}{lccccc}\\\\n'');\n');
    fprintf('fprintf(''\\\\toprule\\\\n'');\n');
    fprintf('fprintf(''\\\\textbf{Test Image} & \\\\textbf{Channel} & \\\\textbf{Horizontal} & \\\\textbf{Vertical} & \\\\textbf{Diagonal} \\\\\\\\\\\\n'');\n');
    fprintf('fprintf(''\\\\midrule\\\\n'');\n');
    
    % Original image correlations
    fprintf('fprintf(''\\\\multirow{3}{*}{\\\\makecell{Monarch\\\\\\\\\\\\scriptsize(Original)}} \\\\\\n'');\n');
    for ch = 1:3
        [horiz, vert, diag] = calculate_correlations(original(:,:,ch));
        fprintf('fprintf('' & %s & %.5f & %.5f & %.5f \\\\\\\\\\\\n'');\n', ...
            channels{ch}, horiz, vert, diag);
    end
    
    % Encrypted image correlations (you can add this section if needed)
    % fprintf('fprintf(''\\\\midrule\\\\n'');\n');
    % fprintf('fprintf(''\\\\multirow{3}{*}{\\\\makecell{Monarch\\\\\\\\\\\\scriptsize(Encrypted)}} \\\\\\n'');\n');
    % for ch = 1:3
    %     [horiz, vert, diag] = calculate_correlations(encrypted(:,:,ch));
    %     fprintf('fprintf('' & %s & %.5f & %.5f & %.5f \\\\\\\\\\\\n'');\n', ...
    %         channels{ch}, horiz, vert, diag);
    % end
    
    fprintf('fprintf(''\\\\end{tabular}\\\\n'');\n\n');
end

function print_cross_correlation_table(original, encrypted, decrypted)
    % Calculate cross-correlations
    channels = {'Monarch (Red)', 'Monarch (Green)', 'Monarch (Blue)'};
    
    fprintf('%% Table 3: Correlation values for different image channels\n');
    fprintf('fprintf(''\\\\caption{Correlation values for different image channels}\\\\n'');\n');
    fprintf('fprintf(''\\\\label{tab:correlation}\\\\n'');\n');
    fprintf('fprintf(''\\\\begin{tabular}{lcc}\\\\n'');\n');
    fprintf('fprintf(''\\\\toprule\\\\n'');\n');
    fprintf('fprintf(''Image Channel & \\\\multicolumn{2}{c}{Correlation} \\\\\\\\\\\\n'');\n');
    fprintf('fprintf(''\\\\cmidrule(lr){2-3}\\\\n'');\n');
    fprintf('fprintf('' & Original-Encrypted & Original-Decrypted \\\\\\\\\\\\n'');\n');
    fprintf('fprintf(''\\\\midrule\\\\n'');\n');
    
    for ch = 1:3
        orig_enc_corr = calculate_cross_correlation(original(:,:,ch), encrypted(:,:,ch));
        orig_dec_corr = calculate_cross_correlation(original(:,:,ch), decrypted(:,:,ch));
        
        fprintf('fprintf(''%s & %.4f & %.4f \\\\\\\\\\\\n'');\n', ...
            channels{ch}, orig_enc_corr, orig_dec_corr);
    end
    
    fprintf('fprintf(''\\\\midrule\\\\n'');\n');
    fprintf('fprintf(''\\\\end{tabular}\\\\n'');\n\n');
end

function print_entropy_table(original, encrypted, decrypted)
    % Calculate entropy values
    channels = {'Monarch (Red)', 'Monarch (Green)', 'Monarch (Blue)'};
    
    fprintf('%% Table 4: Entropy values for different image channels\n');
    fprintf('fprintf(''\\\\caption{Entropy values for different image channels.}\\\\n'');\n');
    fprintf('fprintf(''\\\\label{tab:entropy}\\\\n'');\n');
    fprintf('fprintf(''\\\\begin{tabular}{lcccc}\\\\n'');\n');
    fprintf('fprintf(''\\\\toprule\\\\n'');\n');
    fprintf('fprintf('' & \\\\multicolumn{3}{c}{Entropy} \\\\\\\\\\\\n'');\n');
    fprintf('fprintf(''\\\\cmidrule(lr){2-4}\\\\n'');\n');
    fprintf('fprintf('' Image Channel& Original & Encrypted & Decrypted \\\\\\\\\\\\n'');\n');
    fprintf('fprintf(''\\\\midrule\\\\n'');\n');
    
    for ch = 1:3
        orig_entropy = calculate_entropy(original(:,:,ch));
        enc_entropy = calculate_entropy(encrypted(:,:,ch));
        dec_entropy = calculate_entropy(decrypted(:,:,ch));
        
        fprintf('fprintf(''%s & %.4f & %.4f & %.4f \\\\\\\\\\\\n'');\n', ...
            channels{ch}, orig_entropy, enc_entropy, dec_entropy);
    end
    
    fprintf('fprintf(''\\\\midrule\\\\n'');\n');
    fprintf('fprintf(''\\\\end{tabular}\\\\n'');\n\n');
end

function [horiz, vert, diag] = calculate_correlations(img)
    % Calculate horizontal, vertical, and diagonal correlations
    img = double(img);
    [rows, cols] = size(img);
    
    % Horizontal correlation
    horiz_pixels = img(1:end, 1:end-1);
    horiz_neighbors = img(1:end, 2:end);
    horiz = corr2(horiz_pixels(:), horiz_neighbors(:));
    
    % Vertical correlation
    vert_pixels = img(1:end-1, 1:end);
    vert_neighbors = img(2:end, 1:end);
    vert = corr2(vert_pixels(:), vert_neighbors(:));
    
    % Diagonal correlation
    diag_pixels = img(1:end-1, 1:end-1);
    diag_neighbors = img(2:end, 2:end);
    diag = corr2(diag_pixels(:), diag_neighbors(:));
end

function corr_val = calculate_cross_correlation(img1, img2)
    % Calculate correlation between two images
    img1 = double(img1(:));
    img2 = double(img2(:));
    corr_matrix = corrcoef(img1, img2);
    corr_val = corr_matrix(1, 2);
end
function plot_encryption_analysis_figures(original, encrypted, decrypted)
    % PLOT_ENCRYPTION_ANALYSIS_FIGURES Creates comprehensive visualization for encryption analysis
    % original: original color image
    % encrypted: encrypted color image
    % decrypted: decrypted color image
    
     
    % Color components visualization
    figure('Name', 'Color Channel Analysis', 'Position', [0, 0, 1400, 600]);
    
    % Original image and components
    subplot(2,4,1); 
    imshow(original); 
    title('Original Color Image', 'FontSize', 12, 'FontWeight', 'bold');
    
    % Create color representations of each component
    red_component = original;
    red_component(:,:,2:3) = 0;
    
    green_component = original;
    green_component(:,:,[1 3]) = 0;
    
    blue_component = original;
    blue_component(:,:,1:2) = 0;
    
    % Display RGB components in color
    subplot(2,4,2); imshow(red_component); 
    title('Red Component', 'FontSize', 12, 'FontWeight', 'bold');
    
    subplot(2,4,3); imshow(green_component); 
    title('Green Component', 'FontSize', 12, 'FontWeight', 'bold');
    
    subplot(2,4,4); imshow(blue_component); 
    title('Blue Component', 'FontSize', 12, 'FontWeight', 'bold');
    
    % Encrypted image and components
    subplot(2,4,5); 
    imshow(encrypted); 
    title('Encrypted Color Image', 'FontSize', 12, 'FontWeight', 'bold');
    
    % Create color representations of encrypted components
    encrypted_red = encrypted;
    encrypted_red(:,:,2:3) = 0;
    
    encrypted_green = encrypted;
    encrypted_green(:,:,[1 3]) = 0;
    
    encrypted_blue = encrypted;
    encrypted_blue(:,:,1:2) = 0;
    
    % Display encrypted components in color
    subplot(2,4,6); imshow(encrypted_red); 
    title('Encrypted Red', 'FontSize', 12, 'FontWeight', 'bold');
    
    subplot(2,4,7); imshow(encrypted_green); 
    title('Encrypted Green', 'FontSize', 12, 'FontWeight', 'bold');
    
    subplot(2,4,8); imshow(encrypted_blue); 
    title('Encrypted Blue', 'FontSize', 12, 'FontWeight', 'bold');
    print('Color components visualization0', '-dpng', '-r400');


  



    % Correlation analysis
    figure('Name', 'Pixel Correlation Analysis', 'Position', [0, 0, 1600, 1200]);
    
    % Original image correlations
    plot_all_correlations(original, 'Original');
    print('Original image correlations11', '-dpng', '-r400');

    figure('Name', 'Encrypted image correlations', 'Position', [0, 0, 1600, 1200]);
    % Encrypted image correlations
    plot_all_correlations(encrypted, 'Encrypted');
   print('Encrypted image correlations11', '-dpng', '-r400');

end

function plot_all_correlations(img, img_type)
    colors = [1 0 0; 0 1 0; 0 0 1];
    channels = {'Red', 'Green', 'Blue'};
    img_data = {img(:,:,1), img(:,:,2), img(:,:,3)};
    
    for ch = 1:3
        % Horizontal
        subplot(3,3,ch);
        plot_single_correlation(img_data{ch}, 'Horizontal', channels{ch}, img_type, colors(ch,:));
        
        % Vertical
        subplot(3,3,ch+3);
        plot_single_correlation(img_data{ch}, 'Vertical', channels{ch}, img_type, colors(ch,:));
        
        % Diagonal
        subplot(3,3,ch+6);
        plot_single_correlation(img_data{ch}, 'Diagonal', channels{ch}, img_type, colors(ch,:));
    end
end

function plot_single_correlation(channel, direction, channel_name, img_type, color)
    switch direction
        case 'Horizontal'
            x = channel(:,1:end-1); y = channel(:,2:end);
            ylabel_txt = 'Pixel at (x+1,y)';
        case 'Vertical'
            x = channel(1:end-1,:); y = channel(2:end,:);
            ylabel_txt = 'Pixel at (x,y+1)';
        case 'Diagonal'
            x = channel(1:end-1,1:end-1); y = channel(2:end,2:end);
            ylabel_txt = 'Pixel at (x+1,y+1)';
    end
    
    x = double(x(:)); y = double(y(:));
    idx = randperm(length(x), min(5000, length(x)));
    
    scatter(x(idx), y(idx), 5, color, 'filled');
    axis([0 255 0 255]); grid on;
    title(sprintf('%s %s - %s', img_type, channel_name, direction));
    xlabel('Pixel at (x,y)'); ylabel(ylabel_txt);
end
function plot_chaotic_encryption_figures2(I, C, D)
    % PLOT_CHAOTIC_ENCRYPTION_FIGURES Creates comprehensive visualization figures
    % Inputs:
    %   I - Original image (uint8)
    %   C - Encrypted image (uint8)
    %   D - Decrypted image (uint8)
    
    
    % Create histogram comparison figure
    figure('Name', 'Histogram Analysis', 'Position', [0, 0, 1200, 600], 'Color', 'w');
    
    % Original image histograms
    subplot(2,4,1);
    imshow(I);
    title('Original Monarch Image', 'FontSize', 10, 'FontWeight', 'bold');
    
    % Red channel histogram (original)
    subplot(2,4,2);
    [hR] = imhist(I(:,:,1));
    bar(hR, 'r');
    title('Red Histogram', 'FontSize', 10, 'FontWeight', 'bold');
    xlim([0 255]); grid on;
    
    % Green channel histogram (original)
    subplot(2,4,3);
    [hG] = imhist(I(:,:,2));
    bar(hG, 'g');
    title('Green Histogram', 'FontSize', 10, 'FontWeight', 'bold');
    xlim([0 255]); grid on;
    
    % Blue channel histogram (original)
    subplot(2,4,4);
    [hB] = imhist(I(:,:,3));
    bar(hB, 'b');
    title('Blue Histogram', 'FontSize', 10, 'FontWeight', 'bold');
    xlim([0 255]); grid on;
    
    % Encrypted image histograms
    subplot(2,4,5);
    imshow(C);
    title('Encrypted Monarch Image', 'FontSize', 10, 'FontWeight', 'bold');
    
    % Red channel histogram (encrypted)
    subplot(2,4,6);
    [hR_enc] = imhist(C(:,:,1));
    bar(hR_enc, 'r');
    title('Encrypted Red', 'FontSize', 10, 'FontWeight', 'bold');
    xlim([0 255]); grid on;
    
    % Green channel histogram (encrypted)
    subplot(2,4,7);
    [hG_enc] = imhist(C(:,:,2));
    bar(hG_enc, 'g');
    title('Encrypted Green', 'FontSize', 10, 'FontWeight', 'bold');
    xlim([0 255]); grid on;
    
    % Blue channel histogram (encrypted)
    subplot(2,4,8);
    [hB_enc] = imhist(C(:,:,3));
    bar(hB_enc, 'b');
    title('Encrypted Blue', 'FontSize', 10, 'FontWeight', 'bold');
    xlim([0 255]); grid on;
    
    % Adjust spacing and appearance
    ha = findobj(gcf, 'type', 'axes');
    for i = 1:length(ha)
        set(ha(i), 'FontSize', 8, 'FontWeight', 'bold', ...
                  'XColor', [0.2 0.2 0.2], 'YColor', [0.2 0.2 0.2]);
        if i > 1 % For histograms
            set(ha(i), 'Box', 'on', 'GridAlpha', 0.3, 'MinorGridAlpha', 0.1);
        end
    end
print('Histogram Analysis Encryption Monarch', '-dpng', '-r400');

end
function variance = calculateHistogramVariance(imageData)
    % CALCULATEHISTOGRAMVARIANCE Compute histogram variance for encryption analysis
    %
    % Input:
    %   imageData - Input image (grayscale or color channel data)
    %
    % Output:
    %   variance - Histogram variance value according to Eq. (65)
    %
    % Description:
    %   This function calculates the histogram variance metric used to evaluate
    %   the uniformity of encrypted image distributions. Lower values indicate
    %   better approximation to uniform distribution.
    
    % Validate input
    if nargin < 1
        error('Image data input required');
    end
    
    if ~isnumeric(imageData)
        error('Input must be numeric image data');
    end
    
    % Convert to double and ensure proper range
    imageData = double(imageData);
    if max(imageData(:)) > 255 || min(imageData(:)) < 0
        warning('Image data may not be in 0-255 range. Normalizing...');
        imageData = round(255 * (imageData - min(imageData(:))) / ...
                    (max(imageData(:)) - min(imageData(:))));
    end
    
    % Calculate histogram (256 bins for 0-255 range)
    [counts, ~] = imhist(uint8(imageData), 256);
    
    % Normalize histogram counts
    totalPixels = numel(imageData);
    h = counts / totalPixels;
    
    % Calculate histogram variance using Eq. (65)
    m = 256;
    variance = 0;
    
    % Vectorized computation for efficiency
    [I, J] = meshgrid(1:m, 1:m);
    diffMatrix = (h(I) - h(J)).^2;
    variance = sum(diffMatrix(:)) / (2 * m^2);
    
    % Alternative implementation (more memory efficient for large m)
    % for i = 1:m
    %     for j = 1:m
    %         variance = variance + (h(i) - h(j))^2;
    %     end
    % end
    % variance = variance / (2 * m^2);
end

function [varR, varG, varB] = calculateRGBHistogramVariance(rgbImage)
    % CALCULATERGBHISTOGRAMVARIANCE Compute histogram variance for RGB channels
    %
    % Input:
    %   rgbImage - RGB color image (M×N×3)
    %
    % Output:
    %   varR - Histogram variance for Red channel
    %   varG - Histogram variance for Green channel  
    %   varB - Histogram variance for Blue channel
    
    if size(rgbImage, 3) ~= 3
        error('Input must be a 3-channel RGB image');
    end
    
    % Calculate variance for each channel
    varR = calculateHistogramVariance(rgbImage(:,:,1));
    varG = calculateHistogramVariance(rgbImage(:,:,2));
    varB = calculateHistogramVariance(rgbImage(:,:,3));
end

 function plot3DRGBhist(img)
    % PLOT3DRGBHIST - Plots 3D RGB histogram like example figure (b),(f)
    % Input: img (RGB image, uint8)
    
    if size(img,3) ~= 3
        error('Input must be an RGB image');
    end
    
    % Split channels
    R = img(:,:,1);
    G = img(:,:,2);
    B = img(:,:,3);

    % Compute histograms
    [countsR, binsR] = imhist(R);
    [countsG, binsG] = imhist(G);
    [countsB, binsB] = imhist(B);

    % Plot in 3D
    hold on;
    hR = area3D(binsR, countsR, 1, [1 0 0]); % Red
    hG = area3D(binsG, countsG, 2, [0 1 0]); % Green
    hB = area3D(binsB, countsB, 3, [0 0 1]); % Blue
    hold off;
    
   
    yticks([1 2 3]); yticklabels({'R','G','B'});
    grid on;
    view([-45 30]);
    
end

%% ================= Helper function =================
function h = area3D(bins, counts, yshift, color)
    % Creates shifted filled 3D histogram "area" plot
    X = [bins; flipud(bins)];
    Z = [counts; zeros(size(counts))];
    Y = yshift * ones(size(X));
    h = fill3(X, Y, Z, color, 'FaceAlpha', 0.7, 'EdgeColor', 'none');
end

function plot_corr3D(I, direction, pos, label)
    I = double(I);
    [rows, cols, ch] = size(I);

    switch direction
        case 'horizontal'
            x = I(:,1:end-1,:); 
            y = I(:,2:end,:);
        case 'vertical'
            x = I(1:end-1,:,:); 
            y = I(2:end,:,:);
        case 'diagonal'
            x = I(1:end-1,1:end-1,:); 
            y = I(2:end,2:end,:);
    end

    x = reshape(x,[],3);
    y = reshape(y,[],3);

    subplot(2,4,pos);
    hold on;
    colors = {'r','g','b'};
    for c=1:3
        scatter3(x(:,c),y(:,c),c*ones(size(x,1),1),1,colors{c},'.');
    end
    
 
    title(label);

    % Set z-axis ticks and labels
    zticks([1 2 3]);
    zticklabels({'R','G','B'});

    grid on; 
    view(45,30);
    hold off;
end







function plotImage3D(Original,Encrypted, fignum)
% =========================================================================
% plotImage3D - 3D visualization of image RGB channels
 
    % Get image size
    [H, W, ~] = size(Original);

    % Separate channels
    R = Original(:,:,1);
    G = Original(:,:,2);
    B = Original(:,:,3);

    % Create grid
    [x, y] = meshgrid(1:W, 1:H);
        figure(fignum); 
    set(gcf,'Name', 'Pixel Correlation Comparison', 'Position', [0, 0, 1600, 1200]);
    subplot(2,4,1);
    imshow(Original);
   title('Original Image (Monarch)');
    subplot(2,4,2);
    surf(x, y, double(R), 'FaceColor','flat','EdgeColor','none');
    colormap(gca, [linspace(1,1,256)' linspace(0,1,256)' linspace(0,1,256)']); % red tone
    axis tight; view(45,30);
    title('Red Channel');
    xlabel('W'); ylabel('H'); zlabel('Value');
    subplot(2,4,3);
    surf(x, y, double(G), 'FaceColor','flat','EdgeColor','flat');
    colormap(gca, [linspace(0,1,256)' linspace(1,1,256)' linspace(0,1,256)']); % green tone
    axis tight; view(45,30);
    title('Green Channel');
    xlabel('W'); ylabel('H'); zlabel('Value');
    subplot(2,4,4);
    surf(x, y, double(B), 'FaceColor','flat','EdgeColor','flat');
    colormap(gca, [linspace(0,1,256)' linspace(0,1,256)' linspace(1,1,256)']); % blue tone
    axis tight; view(45,30);
    title('Blue Channel');
    xlabel('W'); ylabel('H'); zlabel('Value');


    %For Encrypted one
    % Get image size
    [H, W, ~] = size(Encrypted);

    % Separate channels
    R = Encrypted(:,:,1);
    G = Encrypted(:,:,2);
    B = Encrypted(:,:,3);

    % Create grid
    [x, y] = meshgrid(1:W, 1:H);
    subplot(2,4,5);
    imshow(Encrypted);
    title('Encrypted Image (Monarch)');
    subplot(2,4,6);
    surf(x, y, double(R), 'FaceColor','flat','EdgeColor','flat');
    colormap(gca, [linspace(1,1,256)' linspace(0,1,256)' linspace(0,1,256)']); % red tone
    axis tight; view(45,30);
  %  title('(b) Red Channel');
    xlabel('W'); ylabel('H'); zlabel('Value');
    subplot(2,4,7);
    surf(x, y, double(G), 'FaceColor','flat','EdgeColor','flat');
    colormap(gca, [linspace(0,1,256)' linspace(1,1,256)' linspace(0,1,256)']); % green tone
    axis tight; view(45,30);
  %  title('(c) Green Channel');
    xlabel('W'); ylabel('H'); zlabel('Value');
    subplot(2,4,8);
    surf(x, y, double(B), 'FaceColor','flat','EdgeColor','flat');
    colormap(gca, [linspace(0,1,256)' linspace(0,1,256)' linspace(1,1,256)']); % blue tone
    axis tight; view(45,30);
 %   title('(d) Blue Channel');
    xlabel('W'); ylabel('H'); zlabel('Value');
print(sprintf('Encrypted_Decrypted1_%d', fignum), '-dpng', '-r400');

 clf;
subplot(2,4,4);
plot3DRGBhist(Original);
subplot(2,4,8);
plot3DRGBhist(Encrypted);
print(sprintf('Encrypted_Decrypted2_%d', fignum), '-dpng', '-r400');

end
