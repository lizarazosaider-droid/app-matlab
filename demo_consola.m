% DEMO_CONSOLA  Ejecuta TODO el analisis sin interfaz (util para verificar y para el informe).
%   1) crea plantillas SIMULADAS  2) calibra k_real  3) convergencia  4) Etapa 2  5) graficas
clear; clc; close all;
crear_plantilla('plantilla_datos_SIMULADOS.csv');
[t, Y, sim] = leer_datos('plantilla_datos_SIMULADOS.csv', 'min');

par = struct('Tamb',18,'T0',41,'m',0.25,'cp',4186,'P',1200,'tf1',max(t), ...
             'dts',[2 0.5 0.1],'usar_kreal',true,'k_manual',0.5,'hcal',0.05, ...
             't_cal',150,'T_antes',18,'T_cal',90);
R1 = etapa1_analisis(par, t, Y);
fprintf('DATOS SIMULADOS: %d\n', sim);
fprintf('k_real = %.5f 1/min (%.3e 1/s), RMSE = %.4f C, R2 = %.5f\n', R1.k_real, R1.k_real/60, R1.rmse, R1.R2);
fprintf('k por repeticion: %s  (media %.5f, std %.5f)\n', mat2str(R1.k_rep,5), R1.k_rep_mean, R1.k_rep_std);
fprintf('P_dis(0) = %.3f +- %.3f W  (%.3f %% de P = %g W)\n', R1.Pdis0, R1.Pdis0_std, R1.ratio, par.P);
fprintf('eta electro-termica (calentamiento) = %.1f %%\n', 100*R1.eta);
for i = 1:numel(R1.conv)
    fprintf('dt=%-4g min: N=%4d  eps_max=%.3e %%  eps_rms=%.3e %%\n', R1.conv(i).dt, R1.conv(i).N, R1.conv(i).emax, R1.conv(i).erms);
end
fprintf('orden observado: %s\n', mat2str(R1.orden,3));

p2 = struct('m1',0.20,'m2',0.50,'k12',0.15,'k2a',R1.k_real,'Tamb',18,'T0',41,'tf',15,'dt',0.05,'tol',0.5);
R2 = etapa2_simular(p2);
fprintf('Etapa 2: t_eq=%.2f min (|dT|min=%.3f C, borde=%d), t_pico(T2)=%.2f min (T2max=%.2f C), t_tol=%.2f min\n', ...
        R2.t_eq, R2.dmin, R2.eq_en_borde, R2.t_pico, R2.T2max, R2.t_tol);
fprintf('Error RK4 estimado (Richardson) T1,T2: %.2e, %.2e C\n', R2.err_rich);

figure; errorbar(t, R1.Tm, R1.Ts, 'ko'); hold on; plot(t, R1.Tfit, 'r-', 'LineWidth', 1.5); grid on;
xlabel('t (min)'); ylabel('T (C)'); legend('Media \pm desv. est.', 'RK4 con k_{real}'); title('Calibracion [DATOS SIMULADOS]');
figure; plot(R2.t, R2.T1, R2.t, R2.T2, 'LineWidth', 1.5); hold on; plot([R2.t_eq R2.t_eq], ylim, 'k--'); grid on;
xlabel('t (min)'); ylabel('T (C)'); legend('T_1','T_2','t_{eq}'); title('Etapa 2');
