function [k, rmse, Tfit, curva] = calibrar_k(tdata, Tdata, Tamb, T0, hcal)
% CALIBRAR_K  Calibra k_real de dT/dt = -k (T - Tamb), T(0)=T0, minimizando el RMSE
% entre la solucion RK4 (propia) y los datos experimentales.
%   tdata, Tdata : instantes (min) y temperaturas (C) -> vectores (se ignoran NaN)
%   hcal         : paso maximo interno de RK4 (min), p.ej. 0.05
%   k [1/min], rmse [C], Tfit = T_RK4(tdata; k_real), curva.k / curva.rmse = barrido
    tdata = tdata(:)';  Tdata = Tdata(:)';
    ok = ~isnan(tdata) & ~isnan(Tdata);
    tdata = tdata(ok);  Tdata = Tdata(ok);
    fun = @(kk) rmse_k(kk, tdata, Tdata, Tamb, T0, hcal);
    [k, rmse, kg, fg] = minimiza_1d(fun, 1e-5, 2, 150);
    Tfit  = pred_newton(k, tdata, Tamb, T0, hcal);
    curva = struct('k', kg, 'rmse', fg);
end

function r = rmse_k(k, tdata, Tdata, Tamb, T0, hcal)
    Tp = pred_newton(k, tdata, Tamb, T0, hcal);
    r  = sqrt(mean((Tdata - Tp).^2));
end

function Tp = pred_newton(k, tdata, Tamb, T0, hcal)
    F  = @(t, u) -k*(u - Tamb);
    Tp = rk4_en_tiempos(F, tdata, T0, hcal);
end
