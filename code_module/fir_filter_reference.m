% fir_filter_analysis_fixed.m
% Lọc FIR Hamming 29-tap, ghi output Q1.15 đúng kiểu, kiểm chứng và hiển thị

clear; clc;

%% --- Config ---
Fs = 200;              % Hz
fc = 3;                % Hz
N_TAPS = 29;
DELAY = (N_TAPS-1)/2;  % = 14

%% --- Đọc input Q1.7 từ file ---
fid = fopen('ECG_Input_Data_Din.txt','r');
assert(fid > 0, 'Không mở được ECG_Input_Data_Din.txt');
C = textscan(fid,'%s'); fclose(fid);

din_u8      = uint8(hex2dec(C{1}));      % unsigned bytes
signal_q7   = typecast(din_u8,'int8');   % signed Q1.7
signal_float = double(signal_q7) / 128;  % scale đúng [-1, 1)

% Trục thời gian đúng theo dữ liệu
N = length(signal_q7);
t = (0:N-1)/Fs;
    
%% --- Thiết kế FIR Hamming ---
h_float = fir1(N_TAPS-1, fc/(Fs/2), 'low', hamming(N_TAPS));
h_float = h_float / sum(h_float);              % DC gain = 1
h_q15   = int16(round(h_float * 32767));       % Q1.15

%% --- Lọc bit-true: Q1.7 * Q1.15 -> Q2.22 -> Q1.15 ---
x_pad = [zeros(1, N_TAPS-1, 'int32'), int32(signal_q7(:)')];
y_ref = zeros(1, N, 'int16');

for n = 1:N
    acc = int32(0);
    % Convolution theo thứ tự cùng chiều (không đảo tap)
    for k = 1:N_TAPS
        acc = acc + x_pad(n + N_TAPS - k) * int32(h_q15(k));
    end
    % Dịch bit về Q1.15 (arithmetic right shift)
    ytmp = bitsra(acc, 7);
    % Saturate
    if ytmp > 32767
        ytmp = 32767;
    elseif ytmp < -32768
        ytmp = -32768;
    end
    y_ref(n) = int16(ytmp);
end

%% --- Ghi output ra file hex đúng kiểu (unsigned 16-bit) ---
fid = fopen('ECG_Output_Reference.txt','w');
assert(fid > 0, 'Không mở được ECG_Output_Reference.txt để ghi');
for i = 1:N
    % mod để đưa signed int16 về khoảng 0..65535 trước khi in hex
    fprintf(fid, '%04X\n', mod(double(y_ref(i)), 2^16));
end
fclose(fid);
fprintf('✅ Ghi %d mẫu vào ECG_Output_Reference.txt\n', N);

%% --- Kiểm chứng nhanh để bắt lỗi làm tròn/saturate ---
y_float = double(y_ref) / 32768;
fprintf('Stats output: min=%.4f, max=%.4f, mean=%.4f\n', min(y_float), max(y_float), mean(y_float));

sat_hi = sum(y_ref == int16(32767));
sat_lo = sum(y_ref == int16(-32768));
fprintf('Saturate: hi=%d (%.2f%%), lo=%d (%.2f%%)\n', ...
    sat_hi, 100*sat_hi/N, sat_lo, 100*sat_lo/N);

disp('5 mẫu đầu và 5 mẫu cuối (int16 -> float):');
disp([double(y_ref(1:5))'/32768, double(y_ref(end-4:end))'/32768]);

%% --- Minh họa tín hiệu sạch 1 Hz để đối chiếu (không bắt buộc) ---
ecg_clean_true = 0.7 * sin(2*pi*1*t);

% Align cho phần phân tích (nếu cần so sánh với clean)
y_float_aligned    = y_float(DELAY+1:end);
ecg_clean_aligned  = ecg_clean_true(1:end-DELAY);
signal_aligned     = signal_float(1:end-DELAY);

% RMSE/MAE với clean (tham khảo)
L_align = min(length(y_float_aligned), length(ecg_clean_aligned));
err     = y_float_aligned(1:L_align) - ecg_clean_aligned(1:L_align);
rmse    = sqrt(mean(err.^2));
mae     = mean(abs(err));
fprintf('FIR %d-tap (Hamming, fc=%.1f Hz): RMSE=%.6f, MAE=%.6f\n', N_TAPS, fc, rmse, mae);

%% --- Vẽ tín hiệu thời gian (giống hình thứ 3 bạn muốn) ---
fig1 = figure('Name','Time-domain signals','Color','w');
tiledlayout(fig1, 3, 1, 'TileSpacing','compact','Padding','compact');

nexttile;
plot(t, ecg_clean_true,'LineWidth',1.2); grid on;
title('ECG gốc (1 Hz)'); ylabel('Amp');

nexttile;
plot(t, signal_float,'LineWidth',1.2); grid on;
title('ECG + nhiễu (ví dụ 1 Hz + nhiễu cao tần)'); ylabel('Amp');

nexttile;
plot(t, y_float,'LineWidth',1.2); grid on;
title('ECG sau FIR Hamming 29-tap (fc=3 Hz) - chưa align');
xlabel('Time (s)'); ylabel('Amp');

%% --- Vẽ sai số sau khi align với tín hiệu sạch (tham khảo) ---
fig2 = figure('Name','Error vs clean ECG','Color','w');
plot(t(1:L_align), err, 'LineWidth',1.2); grid on;
title(sprintf('Sai số giữa Output (align) và ECG gốc (RMSE=%.6f)', rmse));
xlabel('Time (s)'); ylabel('Error'); ylim([-1 1]);

%% --- Đáp ứng tần số, pha, đáp ứng xung ---
[H, F] = freqz(h_float, 1, 4096, Fs);
mag_db   = 20*log10(max(abs(H), 1e-12));
phase_un = unwrap(angle(H));

fig3 = figure('Name','Filter characteristics','Color','w');
tiledlayout(fig3, 3, 1, 'TileSpacing','compact','Padding','compact');

nexttile;
stem(0:N_TAPS-1, h_float, 'filled'); grid on;
title('Đáp ứng xung (impulse response)'); xlabel('Tap index'); ylabel('h[n]');

nexttile;
plot(F, mag_db, 'LineWidth',1.2); grid on;
title('Đáp ứng tần số (magnitude, dB)'); xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');

nexttile;
plot(F, phase_un, 'LineWidth',1.2); grid on;
title('Đáp ứng pha (unwrapped)'); xlabel('Frequency (Hz)'); ylabel('Phase (rad)');

%% --- FFT trước/sau lọc (một phía) ---
X = signal_aligned; Y = y_float_aligned;
L = min(length(X), length(Y)); X = X(1:L); Y = Y(1:L);
f = Fs*(0:(floor(L/2)))/L;

Xf = fft(X); Yf = fft(Y);
P2x = abs(Xf/L); P1x = P2x(1:floor(L/2)+1); P1x(2:end-1) = 2*P1x(2:end-1);
P2y = abs(Yf/L); P1y = P2y(1:floor(L/2)+1); P1y(2:end-1) = 2*P1y(2:end-1);

fig4 = figure('Name','FFT before/after filtering','Color','w');
tiledlayout(fig4, 2, 1, 'TileSpacing','compact','Padding','compact');

nexttile;
plot(f, P1x, 'b', 'LineWidth',1.2); grid on;
title('FFT một phía - trước lọc'); xlabel('Frequency (Hz)'); ylabel('Amplitude');

nexttile;
plot(f, P1y, 'r', 'LineWidth',1.2); grid on;
title('FFT một phía - sau lọc FIR Hamming'); xlabel('Frequency (Hz)'); ylabel('Amplitude');

%% --- Lưu workspace để dùng lại (so sánh với Verilog) ---
save('fir_filter_analysis.mat', ...
    'Fs','fc','N_TAPS','DELAY', 'h_float','h_q15', ...
    'signal_q7','signal_float','y_ref','y_float', ...
    'ecg_clean_true','y_float_aligned','ecg_clean_aligned','signal_aligned');
