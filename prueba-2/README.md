# Prueba 2: Django + React

## Levantar en local

Requisitos: Git y Docker Desktop (o Docker Engine con Compose v2), con el puerto 3000 libre. La primera vez tarda unos minutos, porque descarga las imágenes base e instala las dependencias.

Clonar el repositorio (igual en todos los sistemas):

```bash
git clone https://github.com/mateovranych/craftech.git
cd craftech
```

Levantar la aplicación, con un solo comando (Windows, Linux y macOS):

```bash
docker compose -f prueba-2/docker-compose.yml up --build
```

Aplicación: http://localhost:3000 (la API responde en el mismo puerto, bajo `/api/`).

Para probar: registrar un usuario en la pantalla de registro e iniciar sesión. Para apagar: `docker compose -f prueba-2/docker-compose.yml down` (con `-v` también se borra el volumen de la base).

## Desplegar en la nube (AWS)

Forma más simple, con el mismo Compose en una instancia EC2:

1. Crear una EC2 (Ubuntu) con un security group que abra el puerto 3000 (o el 80, cambiando el mapeo en el Compose) y el 22 solo para mi IP.
2. Instalar Docker y el plugin de Compose, y clonar el repositorio.
3. Cambiar las contraseñas de `backend/.env.postgres` y definir `SECRET_KEY`.
4. `docker compose up -d --build`.

No hace falta cambiar URLs: el frontend llama a `/api/` en su mismo origen y nginx reenvía esas llamadas al backend.

Para producción usaría la arquitectura de la [Prueba 1](../prueba-1/README.md): imágenes en ECR, backend en ECS Fargate, frontend en S3 + CloudFront y base en RDS.

## Demo en AWS (EKS)

Además de kind, desplegué la misma aplicación en un cluster de Kubernetes real en AWS para comprobar que los manifests funcionan fuera de mi máquina. Es una **demo reducida**: no es la arquitectura de producción de la Prueba 1.

- **Qué se crea:** una VPC con subredes públicas y privadas, un cluster EKS con 1 nodo, una base RDS PostgreSQL (`db.t4g.micro`) en lugar del Postgres del cluster, dos repositorios ECR (backend y frontend) y un balanceador creado por Traefik.
- **Cómo:** con Terraform y los módulos de la comunidad [`terraform-aws-modules`](https://registry.terraform.io/namespaces/terraform-aws-modules) para [VPC](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/latest), [EKS](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest) y [RDS](https://registry.terraform.io/modules/terraform-aws-modules/rds/aws/latest). El código está en [infra/](infra/).
- **Aplicación:** los mismos manifests de kind (`k8s/base`) con un overlay (`k8s/aws`) que quita el Postgres del cluster y apunta el servicio `db` al endpoint de RDS.
- **Un comando:** `infra/deploy.ps1` levanta todo y verifica que la página responda y que el registro y el inicio de sesión funcionen contra RDS. `infra/destroy.ps1` lo borra para que no siga cobrando. Requisitos: Windows con PowerShell, AWS CLI con credenciales, Terraform, kubectl, Helm y Docker.
- **Costo:** unos USD 0,29 por hora (unos USD 7 por día). Lo desplegué dos veces y destruí cada uno apenas terminé de probarlo (gasté menos de USD 3 en total); no queda ningún recurso activo.

### Evidencia

Desplegué la demo **dos veces** para comprobar que el procedimiento funciona de punta a punta. La primera vez saqué las capturas y guardé el estado del cluster; la segunda, después de achicar las imágenes con builds multi-stage, grabé el GIF. Cada despliegue crea un balanceador y una base nuevos, con nombres distintos, por eso la URL de la barra de direcciones y el endpoint de RDS no coinciden entre una evidencia y otra. Ninguno de los dos sigue activo.

**Segundo despliegue (GIF).** Registro de un usuario, dashboard y, en las herramientas de desarrollo del navegador, las llamadas `logout` y `login` a `/api/users/` con respuesta 200 del backend (`Server: gunicorn`), todo detrás del balanceador de AWS:

![La aplicación funcionando en AWS: registro, dashboard, logout y login](img/apienaws.gif)

En ese mismo despliegue conecté **Lens** al cluster de EKS para ver los pods en AWS, igual que lo hice con kind: 2 réplicas del backend y 2 del frontend en `Running`, el Job `migrate` en `Succeeded`, Traefik y los componentes del sistema (`aws-node`, `coredns` y `kube-proxy`). Taché el ID de mi cuenta de AWS, que aparecía en el nombre del cluster.

![Lens mostrando los pods del cluster EKS](img/lens.png)

**Primer despliegue (capturas).** La aplicación corriendo detrás del balanceador de AWS (la URL de la barra es la del Load Balancer en `us-east-2`):

![Registro de usuario sobre el balanceador de AWS](img/aws-registro.png)

Después de registrarme e iniciar sesión, el dashboard carga con los datos guardados en RDS:

![Dashboard tras iniciar sesión](img/aws-dashboard.png)

![Pantalla de inicio de sesión](img/aws-login.png)

El estado del cluster de ese primer despliegue antes de destruirlo (nodo `Ready`, pods en `Running`, Job de migración `Completed`, servicio `db` apuntando a RDS y cluster EKS `ACTIVE`) está en [evidencia-aws.txt](evidencia-aws.txt).

## Decisiones

- **Docker Compose:** son tres servicios en una sola máquina; para eso alcanza. Kubernetes lo resuelvo en el [desafío adicional](#kubernetes-local-kind).
- **Backend multi-stage sobre `python:3.10-slim`:** una etapa compila `psycopg2` (con `gcc`, `libc6-dev` y `libpq-dev`) dentro de un virtualenv, y la imagen final copia solo ese virtualenv más `libpq5` y `netcat` (que usa `entrypoint.sh` para esperar a la base). Corre con un usuario sin privilegios y no incluye `.env.postgres`. Pasa de 623 MB a 308 MB.
- **gunicorn:** reemplaza al servidor de desarrollo de Django (`runserver`), que no está pensado para producción.
- **Frontend multi-stage:** Node compila React (sin source maps) y `nginx:stable-alpine-slim` sirve los archivos estáticos, así la imagen final no incluye Node. Pasa de 114 MB a 36 MB.
- **Una sola URL (proxy de nginx):** el frontend llama a `/api/` y nginx lo reenvía al backend. No hace falta CORS ni cambiar URLs según el entorno, y el backend no se expone al exterior.
- **Scripts:** se usa el `entrypoint.sh` del proyecto, ajustado: espera a la base, migra, carga los datos iniciales y arranca el comando del contenedor. Ya no vacía la base en cada arranque. No uso supervisor porque cada contenedor corre un solo proceso. El Dockerfile convierte los finales de línea CRLF a LF.
- **Orden de arranque:** el backend espera al healthcheck (`pg_isready`) de la base.

## Kubernetes local (kind)

Desafío adicional: la misma aplicación en un cluster de Kubernetes local con kind.

Requisitos: Docker, [kind](https://kind.sigs.k8s.io/), kubectl y Helm, con el puerto 8088 libre. La primera vez tarda unos minutos.

Desde la raíz del repositorio, con un solo comando según el sistema:

| Sistema | Comando |
|---|---|
| Windows (PowerShell) | `powershell -ExecutionPolicy Bypass -File prueba-2\k8s\up.ps1` |
| Linux y macOS | `bash prueba-2/k8s/up.sh` |

El script no necesita pasos manuales: comprueba que estén las herramientas y que Docker esté corriendo, crea el cluster, instala el Ingress (Traefik), construye las imágenes y las carga en kind, crea el Secret y aplica los manifests. Al terminar, la aplicación queda en http://localhost:8088. Para borrar todo (igual en todos los sistemas): `kind delete cluster --name craftech`.

### Observabilidad (opcional)

Sobre el mismo cluster de kind, con Helm: métricas con Prometheus, dashboards con Grafana y logs con Loki. Grafana Alloy corre en cada nodo, lee los logs de los pods y los envía a Loki.

Requisitos: haber ejecutado antes el script de kind de arriba y tener Docker con unos 8 GB de memoria (el cluster completo usa cerca de 4 GB). Desde la raíz del repositorio:

| Sistema | Comando |
|---|---|
| Windows (PowerShell) | `powershell -ExecutionPolicy Bypass -File prueba-2\k8s\observability.ps1` |
| Linux y macOS | `bash prueba-2/k8s/observability.sh` |

Al terminar, el script imprime la URL de Grafana, el usuario (`admin`) y la contraseña. La genera el chart al instalar y no está escrita en el repositorio. Grafana queda en http://grafana.localhost:8088, por el mismo Traefik que la aplicación; los navegadores resuelven `*.localhost` a tu máquina sin tocar el archivo `hosts`.

Qué mirar:
- **Dashboards → Kubernetes / Compute Resources / Namespace (Pods)**, con el namespace `craftech`: CPU y memoria del backend, el frontend y la base.
- **Explore → Loki**, con la consulta `{namespace="craftech", app="backend"} |= "api/users"`: los logs de gunicorn, por ejemplo cada login y registro que hagas en la aplicación.

Decisiones:
- **Las versiones de los tres charts están fijadas** (`kube-prometheus-stack` 96.2.1, `loki` 7.7.0 y `alloy` 1.16.1), así quien lo ejecute instala lo mismo que probé.
- **Se desactivan los targets de etcd, scheduler, controller-manager y kube-proxy**: en kind escuchan solo en el localhost del nodo, Prometheus no puede leerlos y figurarían siempre caídos.
- **Loki corre en un solo pod con disco local y retención de 2 días.** Alcanza para kind; en un ambiente real usaría almacenamiento en S3.
- **No se instala en la demo de AWS**: el único nodo tiene unos 3 GiB de memoria disponibles y EKS no trae el driver de discos que necesitaría Loki. Para llevarlo haría falta un segundo nodo y ese driver.

Para sacarlo sin borrar la aplicación: `helm uninstall alloy loki kube-prometheus-stack -n monitoring`.

### Estructura de los manifests

En `k8s/base/` hay un archivo por componente:

| Archivo | Qué contiene |
|---|---|
| `postgres.yaml` | Deployment, Service y volumen persistente de la base |
| `migrate.yaml` | Job que corre las migraciones una sola vez |
| `backend.yaml` | Deployment (2 réplicas, con probes) y Service |
| `frontend.yaml` | Deployment (2 réplicas, con probe) y Service |
| `ingress.yaml` | `/api` va al backend y `/` al frontend |

Los uno con **kustomize** (`kustomization.yaml`), así se aplican con un solo comando y se podrían tener variantes por ambiente sin duplicar archivos.

Dos decisiones:
- **Las migraciones son un Job aparte**, porque con 2 réplicas del backend no quiero que cada pod migre la base al arrancar (`RUN_MIGRATIONS=0` en los pods).
- **La base va en el cluster solo para el entorno local.** En un ambiente real usaría un servicio administrado como RDS.

### Variables de entorno y secretos

En local, el Secret `app-env` se genera a partir de `backend/.env.postgres` con `kubectl create secret`, así las credenciales no están escritas en ningún manifest. Los valores que no son sensibles van en `env` dentro del Deployment.

En un ambiente real:
- Los secretos vendrían de un gestor externo (AWS Secrets Manager) sincronizado al cluster con **External Secrets Operator**; otra opción es Sealed Secrets, que permite versionarlos cifrados.
- Los valores no sensibles irían en un ConfigMap, con un overlay de kustomize por ambiente (dev, staging, production).
- Cada Pod accedería con permisos mínimos (IAM Roles for Service Accounts) en lugar de claves de acceso.
- `.env.postgres` ya venía versionado en el repositorio; no se usaría para datos reales.

## Limitaciones conocidas

- El frontend se sirve con nginx, pero no hay HTTPS: en producción iría detrás de un balanceador o CloudFront con certificado.
- Los archivos estáticos del admin de Django no se sirven (la aplicación usa solo la API).
