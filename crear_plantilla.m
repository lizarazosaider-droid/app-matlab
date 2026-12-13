function crear_plantilla(archivo)
% CREAR_PLANTILLA  Genera archivos CSV de EJEMPLO (DATOS SIMULADOS, NO REALES):
%   <archivo>            -> Etapa 1: t_min, T_rep1_C, T_rep2_C, T_rep3_C (25 pares, cada 30 s)
%   <archivo>_etapa2.csv -> Etapa 2: t_min, T1_C, T2_C (15 min, cada 30 s)
% Sirven para probar el programa de inmediato. REEMPLACE los valores por sus mediciones
% y BORRE la linea de comentario que dice SIMULADOS (el programa la usa para avisar).
    rng(7);
    Tamb = 18;  T0 = 41;  kv = 0.018;                % 1/min (valor ilustrativo)
    t  = (0:0.5:12)';
    Tv = Tamb + (T0 - Tamb)*exp(-kv*t);
    Y  = round(10*(Tv + 0.12*randn(numel(t), 3)))/10;
    Y(1,:) = T0;
    fid = fopen(archivo, 'w');
    fprintf(fid, '# *** DATOS SIMULADOS (NO REALES): reemplazar por mediciones propias y borrar este comentario ***\n');
    fprintf(fid, '# Etapa 1: enfriamiento. Tamb=%.1f C, T0=%.1f C. Tiempo en minutos, temperatura en C.\n', Tamb, T0);
    fprintf(fid, 't_min,T_rep1_C,T_rep2_C,T_rep3_C\n');
    for i = 1:numel(t)
        fprintf(fid, '%.2f,%.1f,%.1f,%.1f\n', t(i), Y(i,1), Y(i,2), Y(i,3));
    end
    fclose(fid);

    p = struct('k12', 0.15, 'k2a', 0.012, 'm1', 0.20, 'm2', 0.50, 'Tamb', Tamb);
    [t2, U] = rk4_acoplado(p, [0 15], 0.5, T0, Tamb);
    U = round(10*(U + 0.12*randn(size(U))))/10;
    U(:,1) = [T0; Tamb];
    [d, n, ~] = fileparts(archivo);
    f2 = fullfile(d, [n '_etapa2.csv']);
    fid = fopen(f2, 'w');
    fprintf(fid, '# *** DATOS SIMULADOS (NO REALES) Etapa 2: reemplazar por mediciones propias y borrar este comentario ***\n');
    fprintf(fid, 't_min,T1_C,T2_C\n');
    for i = 1:numel(t2)
        fprintf(fid, '%.2f,%.1f,%.1f\n', t2(i), U(1,i), U(2,i));
    end
    fclose(fid);
end
