root = fileparts(mfilename('fullpath'));
addpath(root, fullfile(root, 'BitProcessing'), fullfile(root, 'FrequencyProcessing'), fullfile(root, 'TimeProcessing'));
run('test/tx.m');
run('test/OFDM_modulation.m');
run('test/channel_estimation.m');
run('test/convolutional_code.m');
run('test/time_synchronization.m');
