# Prueba 1: Diagrama de red (AWS)

![Diagrama de red](diagrama.svg)

El archivo editable es [diagrama.drawio](diagrama.drawio).

## Arquitectura

Diseñé en AWS una aplicación web de tres capas (entrada, aplicación y datos) en la región **us-east-1**, repartida en **dos zonas de disponibilidad**. Estas son las decisiones, siguiendo el recorrido de un pedido:

1. **Route 53 y ACM:** decidí usar Route 53 para el DNS porque permite apuntar el dominio a CloudFront con un registro alias, sin costo por esas consultas. El certificado para HTTPS lo emite y renueva ACM sin costo.
2. **CloudFront con AWS WAF:** el usuario entra por HTTPS siempre a CloudFront, que responde desde una ubicación cercana y cachea contenido. Le sumé WAF para filtrar ataques comunes (inyección SQL, XSS) y limitar pedidos por IP antes de que lleguen a la aplicación.
3. **Frontend en S3:** el build de JavaScript son archivos estáticos, así que los guardo en un bucket privado que solo CloudFront puede leer (Origin Access Control).
4. **API detrás de un Application Load Balancer:** CloudFront reenvía `/api/*` al ALB. Como frontend y API comparten dominio, no necesito configurar CORS. El ALB está en las subredes públicas de las dos zonas y solo acepta tráfico de CloudFront.
5. **Backend en ECS Fargate:** los contenedores corren en subredes privadas de las dos zonas, y el ALB solo les manda tráfico si pasan el health check.
6. **Datos:** RDS PostgreSQL Multi-AZ en subredes privadas y DynamoDB, al que se llega por un VPC Endpoint.
7. **Salida a internet:** el backend llega a los microservicios externos por un NAT Gateway en cada zona y el Internet Gateway.

## Cómo se cumple cada requisito

### Cargas variables
Uso Auto Scaling en ECS con un objetivo de CPU o de pedidos por tarea (por ejemplo, 60 % de CPU), con un mínimo de dos tareas. CloudFront le saca al backend el tráfico estático y DynamoDB en modo on-demand no requiere planificar capacidad. Así el costo acompaña a la demanda.

### Alta disponibilidad
Si cae una zona, el ALB deja de enviarle tráfico, ECS repone las tareas en la otra y RDS promueve la réplica síncrona, en general en uno o dos minutos y sin cambiar el endpoint. Puse un NAT Gateway por zona para que la salida a internet no dependa de una sola.

### Frontend en JavaScript
Elegí S3 + CloudFront en lugar de un servidor web propio porque un build estático no necesita cómputo: se distribuye y se cachea sin administrar nada.

### Base relacional y no relacional
RDS PostgreSQL guarda lo que necesita relaciones y transacciones (usuarios, pedidos). DynamoDB guarda lo que se consulta por clave y crece mucho (sesiones, eventos).

### Dos microservicios externos
El backend los consume por HTTPS desde la red privada. El NAT Gateway le da IPs de salida fijas, útiles si el proveedor exige una lista de IPs permitidas, y las credenciales se guardan en Secrets Manager. En la aplicación pondría timeouts y reintentos para que la falla de un proveedor no la bloquee.

### Soluciones distribuidas
El ALB, las tareas de ECS y los NAT Gateway están en dos zonas; RDS replica entre zonas; S3 y DynamoDB replican automáticamente en varias; CloudFront y Route 53 son servicios globales.

## Seguridad

Desde internet solo se entra por CloudFront. Cada capa tiene su security group y acepta tráfico únicamente de la anterior: el ALB de CloudFront, el backend del ALB y RDS del backend. El acceso a DynamoDB y a Secrets Manager va por **VPC Endpoints**, sin salir a internet, y no hay credenciales en el código. Los logs y las métricas se centralizan en **CloudWatch**.

## Por qué estos servicios y no otros

- **Fargate y no EKS o EC2:** no administro nodos ni un cluster; para una sola aplicación web, Kubernetes agrega complejidad sin un beneficio claro.
- **RDS y no PostgreSQL en EC2:** AWS se ocupa de los backups, los parches y el failover.
- **DynamoDB y no DocumentDB:** para acceso por clave es más simple y se paga por uso, sin instancias encendidas.

## Costos y trade-offs

Estimé el costo con la AWS Pricing Calculator: **USD 278,13 por mes** (USD 3.337,56 al año), sin impuestos. [Ver la estimación](https://calculator.aws/#/estimate?id=06f62a9ef87863ee661e8168024d660eda9a17b4) o el [PDF](estimate.pdf).

| Servicio | Parámetros | USD/mes |
|---|---|---:|
| RDS PostgreSQL | `db.t4g.medium` Multi-AZ, 20 GB gp3 | 98,77 |
| VPC | 2 NAT Gateways (25 GB c/u), 4 IPv4 públicas, 1 endpoint de interfaz en 2 zonas | 97,17 |
| ECS Fargate | 2 tareas de 0,5 vCPU y 1 GB, todo el mes | 36,04 |
| Application Load Balancer | 1 balanceador, 100 GB | 17,23 |
| CloudFront | 100 GB de salida y 1 millón de pedidos | 13,20 |
| WAF | 1 web ACL, 3 reglas, 1 millón de pedidos | 8,60 |
| CloudWatch | 5 GB de logs, 5 alarmas | 3,02 |
| DynamoDB | On-demand, 5 GB | 2,19 |
| Secrets Manager | 3 secretos | 1,25 |
| Route 53 | 1 zona | 0,50 |
| S3 | 5 GB | 0,16 |
| **Total** | | **278,13** |

### Supuestos
- **Región:** `us-east-1`, por precio y disponibilidad de servicios.
- **Usuarios:** en Sudamérica, por eso CloudFront está calculado con la tarifa de esa zona.
- **Tráfico:** moderado, cerca de 1 millón de pedidos y 100 GB de salida por mes.
- **Tamaños:** lo mínimo que mantiene alta disponibilidad (una tarea por zona y base Multi-AZ).
- **No incluye:** el costo de los microservicios externos, el registro de imágenes ni la transferencia entre zonas. ACM y el endpoint de DynamoDB no tienen costo.

### Con un 30 % menos de presupuesto (unos USD 195)
Primero recortaría lo que no afecta a la base de datos (valores aproximados):

| Cambio | Ahorro | Qué resigno |
|---|---:|---|
| Un solo NAT Gateway | 36 | Si cae su zona, la otra se queda sin salida a internet |
| Quitar el endpoint de Secrets Manager | 15 | Ese tráfico sale por el NAT |
| RDS reservada por un año | 28 | Compromiso de un año |
| Compute Savings Plan para Fargate | 7 | Compromiso de un año |

Quedaría cerca de **USD 192**, con la base todavía en Multi-AZ. Si no pudiera comprometerme un año, pasaría RDS a una sola zona (ahorra unos USD 49), aceptando más tiempo de caída ante una falla.

### Con el doble de tráfico
El costo no se duplica, porque NAT, ALB y RDS se pagan sobre todo por hora. Con 200 GB y 2 millones de pedidos estimo cerca de **USD 335** (un 20 % más), suponiendo que Auto Scaling pasa de 2 a 4 tareas. Lo que más crece es Fargate (+36) y CloudFront (+13). Vigilaría la CPU de RDS: si fuera el cuello de botella, subiría el tamaño de la instancia o agregaría una réplica de lectura.
