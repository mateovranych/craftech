# Prueba 3: CI/CD con nginx

![Pipeline CI/CD de la Prueba 3: el pulso azul recorre el flujo de un push a main hasta staging y el verde el de un tag hasta production](pipeline-animado.svg)

El pulso azul recorre el flujo de un **push a `main`** hasta **staging**; el verde, el de un **tag `v*`** hasta **production**. La línea punteada es el rollback manual.

## Paso a paso

Los números coinciden con los del diagrama.

1. **Desarrollador:** modifico el código (por ejemplo [index.html](index.html)) y hago `git push` a `main`. Para publicar en production creo un tag: `git tag v1.0.0` y `git push origin v1.0.0`.
2. **Repositorio:** GitHub detecta el push o el tag y dispara el workflow.
3. **Job build** (runner de GitHub): construye la imagen de nginx con el `Dockerfile` y la publica con `docker push`, etiquetada con el **SHA del commit**. Si es un tag, le suma también la versión (`v1.0.0`).
4. **GHCR:** el registro de imágenes de GitHub guarda cada imagen. Es lo que permite volver a una versión anterior sin reconstruir nada.
5. **Job deploy** (runner self-hosted, en mi máquina): baja la imagen con ese tag y ejecuta `docker compose -p <ambiente> up -d`. Después comprueba con `curl --fail` que la página responda; si no responde, el job falla. El ambiente sale del disparador: `main` va a **staging** y un tag `v*` va a **production**.

## Cómo funciona el pipeline

Archivo: [.github/workflows/prueba-3.yml](../.github/workflows/prueba-3.yml). Se dispara cuando:

- hago **push a `main`** con cambios en `prueba-3/` (incluido `index.html`): despliega en **staging**;
- creo un **tag `v*`** (por ejemplo `v1.0.0`): despliega en **production**;
- lo ejecuto **a mano** (`workflow_dispatch`): sirve para volver atrás.

Jobs:

1. **build** (runner de GitHub): construye la imagen y la publica en GHCR con el SHA del commit como tag. Si se publica un release, le agrega también el tag de la versión.
2. **deploy** (runner self-hosted): ejecuta `docker compose up -d` con ese tag y después comprueba con `curl` que la página responda. Si no responde, el job falla.

## Ambientes

| Ambiente | Cuándo se despliega | Puerto |
|---|---|---|
| staging | push a `main` | http://localhost:8081 |
| production | tag `v*` | http://localhost:8082 |

Cada ambiente es un proyecto de Compose distinto (`-p staging` y `-p production`), así que corren en contenedores independientes y desplegar uno no toca al otro.

## Versionado de imágenes

Cada build se publica con el **SHA del commit**, que es único, y los releases suman además el tag de versión (`v1.0.0`). Nunca se usa `latest`. Así, en cualquier momento sé exactamente qué commit corre en cada ambiente.

## Rollback

Si un deploy falla o genera un error en production, se vuelve a la versión anterior sin reconstruir nada:

1. Ir a *Actions → Prueba 3 → Run workflow*.
2. Elegir el ambiente (`production`).
3. En `tag`, pegar el SHA de la imagen anterior (está en GHCR o en el historial de commits).

El pipeline saltea el build y vuelve a desplegar esa imagen, que ya está publicada. Después ejecuta el mismo chequeo de que la página responde.

## Cómo probar cada ambiente

1. **Staging:** cambio [index.html](index.html), hago commit y `git push`. En *Actions* pasan *build* y *deploy*, y http://localhost:8081 muestra el cambio.
2. **Production:** `git tag v1.0.0` y `git push origin v1.0.0`. El workflow vuelve a construir, publica la imagen también como `v1.0.0` y despliega en http://localhost:8082. Con `docker ps` se ven los dos ambientes corriendo a la vez.
3. **Rollback:** *Actions → Prueba 3 → Run workflow*, ambiente y SHA completo de una versión anterior. El job *build* aparece como omitido y *deploy* vuelve a publicar esa imagen.

## Demo

**Staging y production:** modifico `index.html` en VS Code, lo subo con `git push` y el pipeline despliega en staging; un tag actualiza production. A la derecha de cada pantalla se ve el runner self-hosted ejecutando el job.

![Staging y production](img/staging-production.gif)

**Rollback:** lo lanzo con `gh workflow run` y vuelvo **staging** (arriba a la izquierda, `:8081`) a una versión anterior sin reconstruir la imagen: el job *build* queda omitido y *deploy* vuelve a publicar la que ya estaba en GHCR. **Production** (arriba a la derecha, `:8082`) no cambia, porque cada ambiente es independiente.

![Rollback](img/rollback.gif)

## Replicar el entorno

1. Hacer un fork y reemplazar `mateovranych/craftech` por el propio en el workflow y en [docker-compose.yml](docker-compose.yml).
2. En una máquina Windows con Docker, registrar el runner desde *Settings → Actions → Runners → New self-hosted runner* y dejarlo corriendo.
3. Si el paquete de GHCR es privado, hacer `docker login ghcr.io` en esa máquina.
4. Modificar [index.html](index.html), hacer commit y push: se despliega staging.
5. Para production: `git tag v1.0.0` y `git push origin v1.0.0`.

## Decisiones

- **GitHub Actions y GHCR:** están integrados con el repositorio y se autentican con `GITHUB_TOKEN`, sin crear credenciales extra.
- **Tag por SHA:** identifica qué commit está corriendo y hace posible el rollback; no se usa `latest`.
- **Staging con `main` y production con tag:** cada cambio se ve primero en staging, y a production solo llega una versión que decido publicar.
- **Runner self-hosted:** permite desplegar en mi máquina sin pagar un servidor ni exponer puertos.
- **Docker Compose:** alcanza para un solo servicio. Con más ambientes o servicios pasaría a Kubernetes.
- **Verificación después del deploy:** un deploy que arranca pero no responde no se considera exitoso.
