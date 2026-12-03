# Wachemo University Durame Campus TPE

This workspace contains the Flutter mobile application and a Laravel 12 REST API in `backend/`. The API uses MySQL for durable application data, signed bearer JWTs for stateless authentication, and a private local `uploads/documents/` directory for shared files.

## Requirements

- PHP 8.2 or newer with `pdo_mysql`, `fileinfo`, `mbstring`, `openssl`, and `zip` extensions
- Composer 2
- MySQL 8 (or a compatible MySQL service)
- Flutter 3.10+ and Dart 3

## Run locally on Windows

Open PowerShell in `backend/` and install the PHP dependencies:

```powershell
Set-Location backend
composer install
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

Create the database in MySQL (enter the local MySQL root password when prompted):

```powershell
mysql -u root -p -e "CREATE DATABASE wcu_tpe CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
```

Edit `backend/.env` and set `DB_HOST`, `DB_PORT`, `DB_DATABASE=wcu_tpe`, `DB_USERNAME`, and `DB_PASSWORD` for that database. Set `JWT_SECRET` to a private random value (for example, generate one with `php -r "echo bin2hex(random_bytes(32)), PHP_EOL;"`). `DATABASE_URL` can be used instead of the individual database fields. Then prepare the application and seed test data:

```powershell
php artisan key:generate
php artisan migrate --seed
```

Start the API bound to every local network interface on port 3000:

```powershell
$env:PORT = '3000'
php artisan serve --host=0.0.0.0 --port=$env:PORT
```

To keep the local API and MySQL available after closing the terminal and start them again when this Windows account signs in, run this once from PowerShell in `backend/`:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-local-api-task.ps1
```

This registers a per-user Task Scheduler task and starts its supervisor immediately. It restarts MySQL or the API if either listener stops. It runs only while this account is signed in; running as a Windows service before sign-in requires administrator access. The supervisor uses `C:\php\php.exe` and `C:\mysql\mysql-8.0.46-winx64\bin\mysqld.exe`, matching the local installation. To remove automatic startup, run `Unregister-ScheduledTask -TaskName 'WCU TPE Local API' -Confirm:$false` in PowerShell.

The health check is `http://127.0.0.1:3000/api/v1/health`. On the Android emulator use `http://10.0.2.2:3000/api/v1`; the Flutter debug build selects this host automatically. For a physical phone, connect it to the same Wi-Fi/hotspot, allow inbound TCP port 3000 in Windows Firewall if prompted, and set the mobile app's API URL to `http://<PC-IP>:3000/api/v1` (find the PC address with `ipconfig`). The server binds to `0.0.0.0`; keep the firewall rule limited to trusted private networks.

If uploads larger than 2 MB are rejected by PHP, enable the provided `backend/php.ini` limits or set `upload_max_filesize=21M` and `post_max_size=22M` in the active PHP configuration, then restart the server.

## Seed accounts

All seeded users have the password `Password123!`:

| Role | Email |
| --- | --- |
| Admin | `admin@wcu.edu.et` |
| Department head | `head@wcu.edu.et` |
| Instructor | `instructor@wcu.edu.et` |
| Student | `student@wcu.edu.et` |
| Student | `student2@wcu.edu.et` |
| Student | `business.student@wcu.edu.et` |

Public registration creates student accounts only. Create privileged roles using the admin user-management API; never expose or reuse the sample password outside local testing.

## Main API routes

All API routes start with `/api/v1` and CORS allows all origins as requested.

- `GET /health`
- `POST /auth/register`, `POST /auth/login`, `GET /auth/me`
- `GET /criteria`, `POST /criteria`
- `GET /student/pending-evaluations`, `POST /evaluations/submit`
- `GET /reports/instructor/{id}`, `GET /reports/department/{id}`
- `POST /files/upload`, `GET /files/inbox`, `GET /files/sent`
- `GET /files/{id}/download`, `DELETE /files/{id}`
- Admin management routes under `/admin`, including users, departments, courses, assignments, enrollments, criteria, and semesters

Send the access token on protected routes as `Authorization: Bearer <token>`. Students' file uploads always enter the admin inbox. Admin uploads can target one student, one department, or all students. Allowed files are PDF, DOC/DOCX, XLS/XLSX, JPG, PNG, and ZIP (maximum 20 MB). Evaluation responses and student submission status are stored in separate tables; rating/comment records contain no student ID.

## Deploy

The root `render.yaml` defines a Docker web service for the Laravel API, a health check, a 1 GB persistent upload disk, and `php artisan migrate --force` as a pre-deploy command. To use it, push the repository to GitHub, create a Blueprint in the Render Dashboard from that repository, and deploy the Blueprint. It uses a paid Starter service in Frankfurt because persistent disks and pre-deploy commands are not available on Render's free web-service plan.

Render does not provide a managed MySQL database. Before deploying, provision a MySQL database with a provider that allows secure connections from Render, then enter its host, database name, username, and password when Render requests the Blueprint's `DB_*` values. If the provider requires a TLS CA certificate, upload it to Render as a secret file and set `MYSQL_ATTR_SSL_CA` to its `/etc/secrets/` path; the Laravel MySQL connection is configured to use that variable. Generate an application key from the `backend/` directory with `php artisan key:generate --show` and enter the result as `APP_KEY`; Render generates `JWT_SECRET` automatically. Keep database credentials and the application key in Render's environment settings, never in Git. `APP_URL` is sourced from the Render service's public URL. The service runs migrations before every deploy; do not run `php artisan migrate --seed` in production because the sample seeder creates accounts with a publicly documented test password.

After the deploy succeeds, verify `https://<your-render-service>.onrender.com/api/v1/health` returns JSON with `status: ok`; the API base URL for clients is the same address ending in `/api/v1`. The persistent disk stores uploaded documents across deploys, but disks are tied to one service instance, prevent zero-downtime deploys, and do not replace database backups. Configure SMTP environment values if password-reset email delivery is required; the default mailer only logs messages.

## Flutter app

Run the app from the repository root with `flutter pub get` followed by `flutter run`. Debug uses port 3000 by default; on a physical phone, update the API URL in the app's server settings to the PC's LAN IP. Release builds require an HTTPS API URL.

### Build and install an Android APK

1. Install Flutter and the Android SDK, then connect to the backend as described above. For Firebase-enabled builds, put the Firebase-generated Android config for `edu.wachemu.tpe` at `android/app/google-services.json`.
2. From the repository root, build a debug APK:

   ```powershell
   flutter pub get
   flutter build apk --debug
   ```

3. The APK is created at `build\app\outputs\flutter-apk\app-debug.apk`. Copy it to the Android phone using USB, cloud storage, or another trusted file-transfer method.
4. On the phone, open the APK with Files/Downloads. If prompted, allow that app to install unknown apps, return to the APK, and tap **Install**.

With Android Platform Tools installed and USB debugging enabled, you can install directly from PowerShell instead:

```powershell
adb install -r .\build\app\outputs\flutter-apk\app-debug.apk
```

The debug APK is intended for testing and local sharing, not public release. Public distribution requires a release build signed with an app-owner-controlled upload key and an HTTPS backend; never share or commit the private signing key. A locally built APK is not automatically hosted for download—upload it to a distribution service you control if users need a download link.