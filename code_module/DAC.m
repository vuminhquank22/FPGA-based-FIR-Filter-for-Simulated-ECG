% =========================================================
% compare_verilog_final_report.m
% So sánh Output Verilog với MATLAB (Khớp mẫu) và Clean (Thực tế)
% Đã bổ sung tính toán MAE theo yêu cầu báo cáo.
% =========================================================
clear; clc; close all;

%% ================== 1. CẤU HÌNH & LOAD DATA ==================
Fs     = 200;      
N_TAPS = 29;
delay  = (N_TAPS-1)/2;   % 14 samples

% --- Load MATLAB Reference ---
fid1 = fopen('ECG_Output_Reference.txt','r');
assert(fid1>0,'Không mở được ECG_Output_Reference.txt');
C1 = textscan(fid1,'%s'); fclose(fid1);
mat_u16 = hex2dec(C1{1});
mat_u16(mat_u16 > 32767) = mat_u16(mat_u16 > 32767) - 65536;
y_matlab = double(int16(mat_u16)) / 32768;

% --- Load Verilog Output ---
fid2 = fopen('ECG_Output_Sim.txt','r');
assert(fid2>0,'Không mở được ECG_Output_Sim.txt');
C2 = textscan(fid2,'%s'); fclose(fid2);
ver_u16 = hex2dec(C2{1});
ver_u16(ver_u16 > 32767) = ver_u16(ver_u16 > 32767) - 65536;
y_verilog = double(int16(ver_u16)) / 32768;

% --- Tạo Clean Input 1Hz (Tín hiệu lý tưởng) ---
N_total   = length(y_verilog);
t_real    = (0:N_total-1)/Fs;
ecg_clean = 0.7 * sin(2*pi*1*t_real);

%% ================== 2. VERILOG vs MATLAB (KHỚP DỮ LIỆU) ==================
% Mục tiêu: Chứng minh phần cứng tính toán đúng như thuật toán phần mềm.
y_mat_part = y_matlab(delay+1:end); 
L_comp     = min(length(y_mat_part), length(y_verilog));
y_mat_final = y_mat_part(1:L_comp);
y_ver_final = y_verilog(1:L_comp);
t_comp      = (0:L_comp-1)/Fs;

% Tính toán sai số
err_hw  = y_ver_final(:) - y_mat_final(:);
rmse_hw = sqrt(mean(err_hw.^2));
mae_hw  = mean(abs(err_hw)); % Bổ sung MAE cho HW vs SW

figure('Name','Kiem chung Hardware vs Software','Color','w');
tiledlayout(2,1,'TileSpacing','compact');
nexttile;
plot(t_comp, y_mat_final, 'b', 'LineWidth', 1.5); hold on;
plot(t_comp, y_ver_final, 'r--', 'LineWidth', 1.2);
grid on; 
title(['So sanh Output: Verilog vs MATLAB (RMSE: ', num2str(rmse_hw, '%.6f'), ')']);
legend('MATLAB (Ref)', 'Verilog (HW)');
ylabel('Amplitude');

nexttile;
plot(t_comp, err_hw, 'k');
grid on; 
title(['Sai so tinh toan (MAE: ', num2str(mae_hw, '%.6f'), ')']);
xlabel('Time (s)'); ylabel('Error');

%% ================== 3. SO SÁNH THỰC TẾ 100% (VS CLEAN) ==================
% Mục tiêu: Quan sát đặc tính vật lý (trễ pha) và hiệu quả khử nhiễu.
L_real   = min(length(y_verilog), length(ecg_clean));
y_v_real = y_verilog(1:L_real);
y_c_real = ecg_clean(1:L_real)';

% Sai số thực tế (bao gồm trễ pha 14 mẫu)
err_real  = y_v_real - y_c_real;
rmse_real = sqrt(mean(err_real.^2));
mae_real  = mean(abs(err_real)); % Bổ sung MAE cho Verilog vs Clean

figure('Name','Phan tich thuc te HardWare vs Clean','Color','w');
tiledlayout(2,1,'TileSpacing','compact');
nexttile;
plot(t_real(1:L_real), y_c_real, 'b', 'LineWidth', 1.5); hold on;
plot(t_real(1:L_real), y_v_real, 'r', 'LineWidth', 1.2);
grid on;
title(['Thuc te: Verilog vs Clean 1Hz (RMSE: ', num2str(rmse_real, '%.6f'), ')']);
legend('Input Sach','Output Verilog');
ylabel('Amplitude');

nexttile;
plot(t_real(1:L_real), err_real, 'Color', [0.5 0.5 0.5]);
grid on;
title(['Sai so thuc te (MAE: ', num2str(mae_real, '%.6f'), ')']);
xlabel('Time (s)'); ylabel('Error');

%% ================== KẾT LUẬN & IN KẾT QUẢ ========================
fprintf('\n================================================\n');
fprintf('KẾT QUẢ PHÂN TÍCH HỆ THỐNG ĐIỆN TIM GIẢ LẬP:\n');
fprintf('1. So voi MATLAB (Kiem chung logic phan cung):\n');
fprintf('   - RMSE = %.6f\n', rmse_hw);
fprintf('   - MAE  = %.6f\n', mae_hw);
fprintf('2. So voi Clean Input (Kiem chung hieu nang thuc te):\n');
fprintf('   - RMSE = %.6f\n', rmse_real);
fprintf('   - MAE  = %.6f\n', mae_real);
fprintf('   - Do tre pha vat ly: %d mau (~%.1f ms)\n', delay, (delay/Fs)*1000);
fprintf('================================================\n');

disp('Ghi chú: RMSE so với Clean phản ánh độ trễ pha 70ms đặc trưng của FIR.');