<?php

use App\Models\User;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rules\Password;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Artisan::command('admin:create-initial {name} {email} {--password-env=ADMIN_BOOTSTRAP_PASSWORD}', function () {
    if (! app()->environment('production')) {
        $this->error('The initial administrator command is only available in production.');

        return 1;
    }

    $lockName = 'wcu_tpe_initial_admin_bootstrap';
    $lockAcquired = DB::connection()->getDriverName() !== 'mysql';
    if (! $lockAcquired) {
        $lockResult = DB::selectOne('SELECT GET_LOCK(?, 5) AS acquired', [$lockName]);
        $lockAcquired = (int) ($lockResult->acquired ?? 0) === 1;
    }
    if (! $lockAcquired) {
        $this->error('Another initial administrator bootstrap is already running.');

        return 1;
    }

    try {
        if (User::query()->where('role', 'admin')->exists()) {
            $this->error('An administrator already exists; bootstrap is one-time only.');

            return 1;
        }

        $passwordEnv = $this->option('password-env');
        if (! is_string($passwordEnv) || ! preg_match('/^[A-Z_][A-Z0-9_]*$/i', $passwordEnv)) {
            $this->error('Provide a valid environment variable name with --password-env.');

            return 1;
        }

        $password = getenv($passwordEnv);
        putenv($passwordEnv);
        unset($_ENV[$passwordEnv], $_SERVER[$passwordEnv]);

        $data = [
            'name' => trim($this->argument('name')),
            'email' => mb_strtolower(trim($this->argument('email'))),
            'password' => is_string($password) ? $password : '',
        ];
        $validator = Validator::make($data, [
            'name' => ['required', 'string', 'max:150'],
            'email' => ['required', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', Password::min(12)->letters()->mixedCase()->numbers()->symbols()],
        ]);

        if ($validator->fails()) {
            $this->error($validator->errors()->first());

            return 1;
        }

        User::query()->create($data + ['role' => 'admin', 'is_active' => true]);
        $this->info('Initial administrator created.');

        return 0;
    } finally {
        if (DB::connection()->getDriverName() === 'mysql') {
            DB::selectOne('SELECT RELEASE_LOCK(?)', [$lockName]);
        }
    }
})->purpose('Create the first production administrator using a secret environment variable');
