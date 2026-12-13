function [k12, rmse, curva] = calibrar_k12(tdata, T1d, T2d, p, hcal)
% CALIBRAR_K12  (opcional) Ajusta k12 del sistema acoplado con datos de la Etapa 2,
% minimizando el RMSE conjunto de T1 y T2 (RK4 propio). p: m1,m2,k2a,Tamb,T0.
    if ~isfield(p, 'T20'), p.T20 = p.Tamb; end
    tdata = tdata(:)';  T1d = T1d(:)';  T2d = T2d(:)';
    ok = ~isnan(tdata) & ~isnan(T1d) & ~isnan(T2d);
    tdata = tdata(ok);  T1d = T1d(ok);  T2d = T2d(ok);
    fun = @(kk) rmse12(kk, tdata, T1d, T2d, p, hcal);
    [k12, rmse, kg, fg] = minimiza_1d(fun, 1e-4, 5, 120);
    curva = struct('k', kg, 'rmse', fg);
end

function r = rmse12(k, tdata, T1d, T2d, p, hcal)
    F = @(t, u) [-k*(u(1) - u(2)); ...
                 (p.m1/p.m2)*k*(u(1) - u(2)) - p.k2a*(u(2) - p.Tamb)];
    U = rk4_en_tiempos(F, tdata, [p.T0; p.T20], hcal);
    r = sqrt(mean([(U(1,:) - T1d).^2, (U(2,:) - T2d).^2]));
end
