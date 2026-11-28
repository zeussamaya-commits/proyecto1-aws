# Proyecto 1 · Mi web en AWS — Librería Tinta

**Alumno:** ZAC · **Entorno:** AWS Academy Learner Lab, región us-east-1

**Vídeo:** [enlace al vídeo](PENDIENTE)

## 1. Arquitectura

![Diagrama de la arquitectura](img/diagrama.png)

| Recurso | Nombre | Configuración |
|---|---|---|
| VPC | `libreria-vpc` | 10.0.0.0/16, resolución DNS y nombres de host DNS activados |
| Subred pública | `libreria-publica` | 10.0.1.0/24, us-east-1a, IP pública automática |
| Gateway de internet | `libreria-igw` | Asociada a `libreria-vpc` |
| Tabla de rutas | `libreria-rt-publica` | 0.0.0.0/0 → `libreria-igw`, asociada a `libreria-publica` |
| Grupo de seguridad | `libreria-web-sg` | HTTP 80 desde 0.0.0.0/0 · SSH 22 solo desde mi IP |
| Instancia 1 | `libreria-web` | Amazon Linux 2023, t3.micro, vockey, `user-data1.sh` |
| Instancia 2 | `libreria-web-2` | Igual que la 1, con `user-data2.sh` |
| Zona privada Route 53 | `libreria.lab` | Asociada a `libreria-vpc` |

## 2. Nivel básico

### B1. La red
![VPC](img/b1-vpc.png)
![Subred](img/b1-subred.png)
![Internet Gateway](img/b1-igw.png)
![Tabla de rutas](img/b1-rutas.png)

**¿Por qué la subred es pública?** Porque su tabla de rutas envía el tráfico 0.0.0.0/0 a un Internet Gateway y las instancias reciben IP pública automáticamente. Así la web es accesible desde Internet.

### B2. La seguridad
![Grupo de seguridad](img/b2-sg.png)

**¿Por qué SSH solo desde mi IP?** El puerto 22 da control total del servidor. Si se abriera a 0.0.0.0/0, cualquiera en Internet podría intentar entrar por fuerza bruta. Limitándolo a mi IP, solo yo puedo administrarlo, mientras que HTTP (80) sí queda abierto a todos porque la web es pública.

### B3. El servidor web
![Instancia](img/b3-instancia.png)
![Web funcionando](img/b3-web.png)

### B4. Cálculo de costes
- Enlace de la estimación: <https://calculator.aws/#/estimate?id=814d84681deeef01b80b0d0849bf8f04e277c7d9>
- Coste mensual (us-east-1, bajo demanda, 24/7 = 730 h): t3.micro 7,59 USD + EBS gp3 8 GB 0,64 USD → **8,23 USD/mes** (98,76 USD al año).
- La estimación no incluye la IPv4 pública, que AWS cobra aparte (0,005 USD/h ≈ 3,65 USD/mes por instancia), ni la transferencia de datos de salida, despreciable para una web tan pequeña.
- Cómo abaratarlo: apagar la instancia fuera del horario de la librería, o usar Savings Plans / instancias reservadas si va a estar encendida todo el año.

## 3. Nivel medio · DNS ponderado

| Registro | Tipo | Identificador | Peso | Valor (IP privada) |
|---|---|---|---|---|
| `web.libreria.lab` | A | servidor1 | 80 | 10.0.1.230 (`libreria-web`) |
| `web.libreria.lab` | A | servidor2 | 20 | 10.0.1.19 (`libreria-web-2`) |

TTL de 1 segundo: con un TTL mayor el resolvedor de la VPC guarda la respuesta y todas las peticiones seguidas van al mismo servidor.

![Zona privada y registros](img/m1-route53.png)
![Las tres instancias del proyecto](img/m1-instancias.png)
![Servidor 2](img/m1-web2.png)

Comprobación desde una instancia de la VPC:

```bash
dig +short web.libreria.lab
for i in $(seq 1 30); do curl -s http://web.libreria.lab | grep -o 'Servidor [12]'; sleep 2; done | sort | uniq -c
```

Resultado obtenido desde `libreria-web`: **24 respuestas del Servidor 1 y 6 del Servidor 2** (80 % / 20 %).

![Comprobación DNS](img/m1-dig-curl.png)

### M2. Coste actualizado
- Enlace de la estimación: <https://calculator.aws/#/estimate?id=8e0e24f542f2e266c5fc96aba8f5282bb4c37a5e>
- Coste mensual: 2 × (t3.micro + EBS gp3 8 GB) 16,46 USD + Route 53 zona alojada 0,50 USD + 1 millón de consultas 0,40 USD → **17,36 USD/mes**.
- Añadir el segundo servidor duplica el coste de cómputo; el DNS privado apenas suma 0,90 USD/mes. Como en B4, no incluye las IPv4 públicas (≈ 3,65 USD/mes cada una).

## 4. Nivel avanzado · Despliegue con la CLI

El script [`scripts/desplegar.sh`](scripts/desplegar.sh) repite B2 y B3 desde la terminal reutilizando la red de B1.

```bash
cd scripts
./desplegar.sh
```

Salida obtenida:

```
Instancia creada: i-0e1ec8f4c72947547
Abre en el navegador: http://44.215.69.184
```

![Salida del script](img/a-salida-script.png)
![Web desplegada por el script](img/a-web-cli.png)

Además, [`scripts/montar-infra.sh`](scripts/montar-infra.sh) crea con la CLI toda la infraestructura de B1, B2, B3 y M1 (VPC, subred, IGW, tabla de rutas, grupo de seguridad, los dos servidores y la zona privada con los registros ponderados). Si la red ya existe, la reutiliza.

## 5. Uso de IA

- **Herramienta:** Claude (Claude Code).
- **Prompts útiles:**
  1. «Estoy en un AWS Academy Learner Lab, región us-east-1. Crea con la AWS CLI la VPC, subred pública, IGW, tabla de rutas y grupo de seguridad del enunciado, con estos nombres y rangos…»
  2. «Completa los TODO de `desplegar.sh` para que espere a que la instancia arranque y muestre su IP pública.»
  3. «Comprueba desde una instancia de la VPC que `web.libreria.lab` reparte el tráfico 80/20.»
- **Errores detectados y cómo se corrigieron:**
  1. **AMI `None`.** El primer script falló con `InvalidAMIID.Malformed: Invalid id: "None"`. En Git Bash para Windows, la ruta `/aws/service/ami-amazon-linux-latest/...` se convertía automáticamente en una ruta de Windows y `ssm get-parameters` no encontraba el parámetro. Se corrigió con `export MSYS_NO_PATHCONV=1` al principio de los scripts.
  2. **Reparto DNS que no se veía.** Con TTL 10 s y peticiones cada segundo, las 20 respuestas venían del Servidor 1, porque el resolvedor de la VPC guarda la respuesta. Se bajó el TTL a 1 s y se espaciaron las peticiones: 24/6.
  3. **Error SSL de la CLI.** `CERTIFICATE_VERIFY_FAILED`: el antivirus (Avast) inspecciona el HTTPS con su propio certificado. Se añadió ese certificado a un `ca_bundle` en `~/.aws/config`, sin desactivar el antivirus.
  4. **Acentos rotos en la web** («LibrerÃa»). En Windows la AWS CLI leía user-data1.sh con la codificación del sistema y no como UTF-8. Se corrigió con export AWS_CLI_FILE_ENCODING=UTF-8 en los scripts, y en los servidores ya creados se recodificó index.html con iconv.
  5. **Credenciales no encontradas.** El fichero se había guardado como `credentials.txt`; tiene que llamarse `credentials`, sin extensión.
