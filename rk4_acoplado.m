function [t, U] = rk4_acoplado(p, tspan, h, T10, T20)
% RK4_ACOPLADO  RK4 propio para el sistema de 2 EDOs acopladas (Etapa 2):
%     dT1/dt = -k12 (T1 - T2)                                   (Ec. 2)
%     dT2/dt = (m1/m2) k12 (T1 - T2) - k2a (T2 - Tamb)          (Ec. 3)
%
%   p : struct con campos k12, k2a, m1, m2, Tamb (k en 1/tiempo; mismo tiempo que h)
%   U : 2 x (N+1)  ->  U(1,:) = T1,  U(2,:) = T2
%
%   Pendientes explicitas (a_j para T1, b_j para T2; equivalen a k_{j,1}, k_{j,2}):
%     a1 = f1(T1,T2)                       b1 = f2(T1,T2)
%     a2 = f1(T1+h/2 a1, T2+h/2 b1)        b2 = f2(T1+h/2 a1, T2+h/2 b1)
%     a3 = f1(T1+h/2 a2, T2+h/2 b2)        b3 = f2(T1+h/2 a2, T2+h/2 b2)
%     a4 = f1(T1+h a3,   T2+h b3)          b4 = f2(T1+h a3,   T2+h b3)
%   T1 <- T1 + h/6 (a1+2a2+2a3+a4) ;  T2 <- T2 + h/6 (b1+2b2+2b3+b4)
    f1 = @(A, B) -p.k12*(A - B);
    f2 = @(A, B) (p.m1/p.m2)*p.k12*(A - B) - p.k2a*(B - p.Tamb);

    N = max(1, ceil((tspan(2) - tspan(1))/h - 1e-9));
    t = tspan(1) + (0:N)*h;
    t(end) = tspan(2);
    T1 = zeros(1, N+1);  T2 = zeros(1, N+1);
    T1(1) = T10;         T2(1) = T20;
    for i = 1:N
        hi = t(i+1) - t(i);
        a1 = f1(T1(i), T2(i));
        b1 = f2(T1(i), T2(i));
        a2 = f1(T1(i) + hi/2*a1, T2(i) + hi/2*b1);
        b2 = f2(T1(i) + hi/2*a1, T2(i) + hi/2*b1);
        a3 = f1(T1(i) + hi/2*a2, T2(i) + hi/2*b2);
        b3 = f2(T1(i) + hi/2*a2, T2(i) + hi/2*b2);
        a4 = f1(T1(i) + hi*a3,   T2(i) + hi*b3);
        b4 = f2(T1(i) + hi*a3,   T2(i) + hi*b3);
        T1(i+1) = T1(i) + hi/6*(a1 + 2*a2 + 2*a3 + a4);
        T2(i+1) = T2(i) + hi/6*(b1 + 2*b2 + 2*b3 + b4);
    end
    U = [T1; T2];
end
