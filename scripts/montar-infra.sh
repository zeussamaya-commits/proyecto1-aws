#!/bin/bash
# Proyecto 1 · Montaje de la infraestructura (B1, B2, B3 y M1) con la AWS CLI
set -euo pipefail
export AWS_CLI_FILE_ENCODING=UTF-8   # leer user-data como UTF-8 (si no, en Windows se rompen los acentos)
export AWS_PAGER=""
export MSYS_NO_PATHCONV=1     # Git Bash: no convertir /aws/service/... en rutas de Windows
export PATH="$PATH:/c/Program Files/Amazon/AWSCLIV2"
cd "$(dirname "$0")"

REGION="us-east-1"
ALUMNO="ZAC"
MI_IP="$(curl -s https://checkip.amazonaws.com | tr -d '[:space:]')/32"

paso() { echo; echo "=== $* ==="; }
tag()  { echo "ResourceType=$1,Tags=[{Key=Name,Value=$2},{Key=Proyecto,Value=P1},{Key=Alumno,Value=$ALUMNO}]"; }

VPC_ID=$(aws ec2 describe-vpcs --region $REGION --filters Name=tag:Name,Values=libreria-vpc --query 'Vpcs[0].VpcId' --output text)
if [ "$VPC_ID" != "None" ]; then
  paso "La red y el grupo de seguridad ya existen: se reutilizan"
  SUBNET_ID=$(aws ec2 describe-subnets --region $REGION --filters Name=tag:Name,Values=libreria-publica --query 'Subnets[0].SubnetId' --output text)
  SG_ID=$(aws ec2 describe-security-groups --region $REGION --filters Name=group-name,Values=libreria-web-sg Name=vpc-id,Values="$VPC_ID" --query 'SecurityGroups[0].GroupId' --output text)
  echo "VPC: $VPC_ID · Subred: $SUBNET_ID · SG: $SG_ID"
else

# ---------- B1. La red ----------
paso "B1 · VPC libreria-vpc (10.0.0.0/16)"
VPC_ID=$(aws ec2 create-vpc --region $REGION --cidr-block 10.0.0.0/16 \
  --tag-specifications "$(tag vpc libreria-vpc)" --query Vpc.VpcId --output text)
aws ec2 wait vpc-available --region $REGION --vpc-ids "$VPC_ID"
aws ec2 modify-vpc-attribute --region $REGION --vpc-id "$VPC_ID" --enable-dns-support '{"Value":true}'
aws ec2 modify-vpc-attribute --region $REGION --vpc-id "$VPC_ID" --enable-dns-hostnames '{"Value":true}'
echo "VPC: $VPC_ID (resolución DNS y nombres de host DNS activados)"

paso "B1 · Subred libreria-publica (10.0.1.0/24, us-east-1a)"
SUBNET_ID=$(aws ec2 create-subnet --region $REGION --vpc-id "$VPC_ID" \
  --cidr-block 10.0.1.0/24 --availability-zone us-east-1a \
  --tag-specifications "$(tag subnet libreria-publica)" --query Subnet.SubnetId --output text)
aws ec2 modify-subnet-attribute --region $REGION --subnet-id "$SUBNET_ID" --map-public-ip-on-launch
echo "Subred: $SUBNET_ID (IP pública automática activada)"

paso "B1 · Internet Gateway libreria-igw"
IGW_ID=$(aws ec2 create-internet-gateway --region $REGION \
  --tag-specifications "$(tag internet-gateway libreria-igw)" \
  --query InternetGateway.InternetGatewayId --output text)
aws ec2 attach-internet-gateway --region $REGION --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"
echo "IGW: $IGW_ID (asociada a libreria-vpc)"

paso "B1 · Tabla de rutas libreria-rt-publica"
RT_ID=$(aws ec2 create-route-table --region $REGION --vpc-id "$VPC_ID" \
  --tag-specifications "$(tag route-table libreria-rt-publica)" \
  --query RouteTable.RouteTableId --output text)
aws ec2 create-route --region $REGION --route-table-id "$RT_ID" \
  --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID" > /dev/null
aws ec2 associate-route-table --region $REGION --route-table-id "$RT_ID" --subnet-id "$SUBNET_ID" > /dev/null
echo "Tabla de rutas: $RT_ID (0.0.0.0/0 -> $IGW_ID, asociada a la subred)"

# ---------- B2. La seguridad ----------
paso "B2 · Grupo de seguridad libreria-web-sg"
SG_ID=$(aws ec2 create-security-group --region $REGION --group-name libreria-web-sg \
  --description "Web Libreria Tinta" --vpc-id "$VPC_ID" \
  --tag-specifications "$(tag security-group libreria-web-sg)" --query GroupId --output text)
aws ec2 authorize-security-group-ingress --region $REGION --group-id "$SG_ID" \
  --ip-permissions "IpProtocol=tcp,FromPort=80,ToPort=80,IpRanges=[{CidrIp=0.0.0.0/0,Description=HTTP publico}]" > /dev/null
aws ec2 authorize-security-group-ingress --region $REGION --group-id "$SG_ID" \
  --ip-permissions "IpProtocol=tcp,FromPort=22,ToPort=22,IpRanges=[{CidrIp=$MI_IP,Description=SSH solo mi IP}]" > /dev/null
echo "SG: $SG_ID (HTTP 80 desde 0.0.0.0/0, SSH 22 desde $MI_IP)"
fi

# ---------- B3 y M1. Servidores web ----------
AMI_ID=$(aws ssm get-parameters --region $REGION \
  --names /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query "Parameters[0].Value" --output text)

lanzar() {  # $1 = nombre, $2 = fichero user-data
  aws ec2 run-instances --region $REGION --image-id "$AMI_ID" --instance-type t3.micro \
    --key-name vockey --subnet-id "$SUBNET_ID" --security-group-ids "$SG_ID" \
    --user-data "file://$2" --tag-specifications "$(tag instance "$1")" \
    --query "Instances[0].InstanceId" --output text
}

paso "B3 · Instancia libreria-web (AMI $AMI_ID)"
I1=$(lanzar libreria-web user-data1.sh); echo "Servidor 1: $I1"
paso "M1 · Instancia libreria-web-2"
I2=$(lanzar libreria-web-2 user-data2.sh); echo "Servidor 2: $I2"

echo "Esperando a que arranquen..."
aws ec2 wait instance-running --region $REGION --instance-ids "$I1" "$I2"
aws ec2 describe-instances --region $REGION --instance-ids "$I1" "$I2" \
  --query "Reservations[].Instances[].[Tags[?Key=='Name']|[0].Value,InstanceId,PublicIpAddress,PrivateIpAddress]" --output table
IP1=$(aws ec2 describe-instances --region $REGION --instance-ids "$I1" --query "Reservations[0].Instances[0].PrivateIpAddress" --output text)
IP2=$(aws ec2 describe-instances --region $REGION --instance-ids "$I2" --query "Reservations[0].Instances[0].PrivateIpAddress" --output text)

# ---------- M1. DNS ponderado ----------
paso "M1 · Zona privada libreria.lab"
ZONE_ID=$(aws route53 create-hosted-zone --name libreria.lab \
  --caller-reference "libreria-$(date +%s)" \
  --vpc VPCRegion=$REGION,VPCId="$VPC_ID" \
  --hosted-zone-config Comment="Proyecto 1 ZAC",PrivateZone=true \
  --query HostedZone.Id --output text | sed 's#/hostedzone/##')
echo "Zona: $ZONE_ID"

paso "M1 · Registros A ponderados web.libreria.lab (80 / 20)"
cat > registros-dns.json <<EOF
{
  "Comment": "Reparto 80/20 entre los dos servidores",
  "Changes": [
    {"Action": "CREATE", "ResourceRecordSet": {"Name": "web.libreria.lab", "Type": "A",
      "SetIdentifier": "servidor1", "Weight": 80, "TTL": 1,
      "ResourceRecords": [{"Value": "$IP1"}]}},
    {"Action": "CREATE", "ResourceRecordSet": {"Name": "web.libreria.lab", "Type": "A",
      "SetIdentifier": "servidor2", "Weight": 20, "TTL": 1,
      "ResourceRecords": [{"Value": "$IP2"}]}}
  ]
}
EOF
aws route53 change-resource-record-sets --hosted-zone-id "$ZONE_ID" \
  --change-batch file://registros-dns.json --query ChangeInfo.Status --output text
aws route53 list-resource-record-sets --hosted-zone-id "$ZONE_ID" \
  --query "ResourceRecordSets[?Type=='A'].[Name,SetIdentifier,Weight,ResourceRecords[0].Value]" --output table

paso "Hecho"
echo "VPC_ID=$VPC_ID"
echo "SUBNET_ID=$SUBNET_ID"
echo "SG_ID=$SG_ID"
echo "ZONE_ID=$ZONE_ID"
