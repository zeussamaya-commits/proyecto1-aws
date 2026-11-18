#!/bin/bash
dnf install -y nginx
systemctl enable --now nginx

cat > /usr/share/nginx/html/index.html <<EOF
<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <title>Librería Tinta</title>
  <style>
    body { font-family: Georgia, serif; max-width: 680px; margin: 40px auto; padding: 0 16px; color: #222; }
    h1 { color: #1d3557; }
    .servidor { background: #1d3557; color: #fff; padding: 4px 10px; border-radius: 4px; }
  </style>
</head>
<body>
  <h1>Librería Tinta</h1>
  <p><span class="servidor">Servidor 1</span></p>
  <p>Tu librería de barrio.</p>
  <h2>Horario</h2>
  <p>Lunes a viernes: 10:00–14:00 y 17:00–20:30<br>Sábados: 10:00–14:00</p>
  <h2>Dirección</h2>
  <p>Calle del Papel, 12 · 28010 Madrid</p>
  <h2>Recomendación del mes</h2>
  <p><em>El infinito en un junco</em>, de Irene Vallejo: un viaje por la historia de los libros.</p>
  <hr>
  <small>Desplegado por ZAC en el servidor $(hostname) el $(date '+%d/%m/%Y %H:%M')</small>
</body>
</html>
EOF
