function U = rk4_en_tiempos(F, tdata, u0, hmax)
% RK4_EN_TIEMPOS  Integra con RK4 propio y devuelve u(t) EXACTAMENTE en los
% instantes de medicion tdata (subdividiendo cada intervalo con paso <= hmax).
%   u0 es la condicion inicial en t = 0. tdata debe estar ordenado y ser >= 0.
%   U : n x numel(tdata)
    tdata = tdata(:)';  u0 = u0(:);
    prep = tdata(1) > 0;                 % si no hay dato en t = 0, se antepone
    if prep, tg = [0 tdata]; else, tg = tdata; end
    Ug = zeros(numel(u0), numel(tg));
    Ug(:,1) = u0;
    for j = 1:numel(tg)-1
        seg  = tg(j+1) - tg(j);
        nsub = max(1, ceil(seg/hmax - 1e-9));
        [~, Us] = rk4_sistema(F, [tg(j) tg(j+1)], seg/nsub, Ug(:,j));
        Ug(:,j+1) = Us(:,end);
    end
    if prep, U = Ug(:,2:end); else, U = Ug; end
end
