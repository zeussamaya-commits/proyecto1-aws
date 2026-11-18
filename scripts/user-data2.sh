#!/bin/bash
dnf install -y nginx
systemctl enable --now nginx

cat > /usr/share/nginx/html/index.html <<EOF
<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <title>Librería Tinta · v2</title>
  <style>
    body { font-family: Georgia, serif; max-width: 680px; margin: 40px auto; padding: 0 16px; color: #222; background: #fff8e7; }
    h1 { color: #9d0208; }
    .servidor { background: #9d0208; color: #fff; padding: 4px 10px; border-radius: 4px; }
  </style>
</head>
<body>
  <h1>Librería Tinta · Versión 2</h1>
  <p><span class="servidor">Servidor 2</span></p>
  <p>Tu librería de barrio, ahora con club de lectura.</p>
  <h2>Horario</h2>
  <p>Lunes a viernes: 10:00–14:00 y 17:00–20:30<br>Sábados: 10:00–14:00</p>
  <h2>Novedad</h2>
  <p>Club de lectura todos los jueves a las 19:00. Este mes: <em>La sombra del viento</em>, de Carlos Ruiz Zafón.</p>
  <hr>
  <small>Desplegado por ZAC en el servidor $(hostname) el $(date '+%d/%m/%Y %H:%M')</small>
</body>
</html>
EOF
