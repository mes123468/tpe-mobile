<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\JwtTokenService;
use App\Support\UserPresenter;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Password as PasswordBroker;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;
use Throwable;

class AuthController extends Controller
{
    public function __construct(private readonly JwtTokenService $tokens) {}

    public function register(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150'],
            'email' => ['required', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'confirmed', Password::min(10)->letters()->numbers()],
            'department_id' => ['nullable', 'integer', 'exists:departments,id'],
            'phone' => ['nullable', 'string', 'max:40'],
            'employee_or_student_id' => ['nullable', 'string', 'max:100', 'unique:users,employee_or_student_id'],
        ]);
        $user = User::query()->create($data + ['role' => 'student']);

        return response()->json(['data' => [
            'user' => UserPresenter::present($user),
            'token' => $this->tokens->issue($user->id),
        ]], 201);
    }

    public function login(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
        ]);
        $user = User::query()->where('email', mb_strtolower($data['email']))->first();

        if ($user === null || ! $user->is_active || ! Hash::check($data['password'], $user->password)) {
            return response()->json(['message' => 'The provided credentials are incorrect.'], 401);
        }

        return response()->json(['data' => [
            'user' => UserPresenter::present($user),
            'token' => $this->tokens->issue($user->id),
        ]]);
    }

    public function me(Request $request): JsonResponse
    {
        return response()->json(['data' => ['user' => UserPresenter::present($request->user())]]);
    }

    public function changePassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'current_password' => ['required', 'string'],
            'password' => ['required', 'confirmed', Password::min(8)],
        ]);
        $user = $request->user();
        if (! Hash::check($data['current_password'], $user->password)) {
            throw ValidationException::withMessages([
                'current_password' => ['The current password is incorrect.'],
            ]);
        }

        $user->forceFill([
            'password' => $data['password'],
            'remember_token' => Str::random(60),
        ])->save();

        return response()->json(['message' => 'Password changed.']);
    }

    public function requestPasswordReset(Request $request): JsonResponse
    {
        $request->validate(['email' => ['required', 'email']]);

        if (! $this->passwordResetMailConfigured()) {
            return response()->json(['message' => 'Password reset email delivery is not configured.'], 503);
        }

        try {
            PasswordBroker::sendResetLink($request->only('email'));
        } catch (Throwable $exception) {
            Log::error('Password reset email delivery failed.', ['exception' => $exception::class]);

            return response()->json(['message' => 'Password reset email delivery is temporarily unavailable.'], 503);
        }

        return response()->json(['message' => 'If the account exists, password reset instructions have been sent.']);
    }

    private function passwordResetMailConfigured(): bool
    {
        $mailer = config('mail.default');
        if (app()->environment('production') && in_array($mailer, ['log', 'array'], true)) {
            return false;
        }

        if ($mailer === 'resend' && blank(config('services.resend.key'))) {
            return false;
        }

        return filled(config('mail.from.address'));
    }

    public function resetPassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'token' => ['required', 'string'],
            'password' => ['required', 'confirmed', Password::min(8)],
        ]);
        $status = PasswordBroker::reset($data, function (User $user, string $password): void {
            $user->forceFill([
                'password' => $password,
                'remember_token' => Str::random(60),
            ])->save();
            event(new PasswordReset($user));
        });

        if ($status !== PasswordBroker::PASSWORD_RESET) {
            return response()->json(['message' => 'The password reset token is invalid or expired.'], 422);
        }

        return response()->json(['message' => 'Password reset.']);
    }

    public function logout(Request $request): JsonResponse
    {
        $token = $request->bearerToken();
        if ($token !== null) {
            $this->tokens->revoke($token);
        }

        return response()->json(['message' => 'Logged out.']);
    }
}
