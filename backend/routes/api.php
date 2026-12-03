<?php

use App\Http\Controllers\Api\AdminController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CriterionController;
use App\Http\Controllers\Api\DeviceTokenController;
use App\Http\Controllers\Api\EvaluationController;
use App\Http\Controllers\Api\FileController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\ReportController;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::get('/health', function () {
        try {
            DB::connection()->select('select 1');
        } catch (Throwable) {
            return response()->json(['status' => 'error', 'database' => 'unavailable'], 503);
        }

        return response()->json(['status' => 'ok', 'database' => 'ok']);
    });

    Route::prefix('auth')->group(function () {
        Route::post('/register', [AuthController::class, 'register']);
        Route::post('/login', [AuthController::class, 'login']);
        Route::post('/password/forgot', [AuthController::class, 'requestPasswordReset']);
        Route::post('/password/reset', [AuthController::class, 'resetPassword']);
    });

    Route::get('/criteria', [CriterionController::class, 'index']);

    Route::middleware('jwt')->group(function () {
        Route::get('/auth/me', [AuthController::class, 'me']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::put('/auth/password', [AuthController::class, 'changePassword']);
        Route::post('/devices/fcm-token', [DeviceTokenController::class, 'store']);
        Route::delete('/devices/fcm-token', [DeviceTokenController::class, 'destroy']);
        Route::get('/notifications', [NotificationController::class, 'index']);
        Route::post('/notifications/{id}/read', [NotificationController::class, 'markRead'])->whereNumber('id');
        Route::get('/periods/active', [EvaluationController::class, 'activePeriod']);
        Route::get('/evaluations/form', [EvaluationController::class, 'form']);
        Route::get('/student/pending-evaluations', [EvaluationController::class, 'pending']);
        Route::get('/evaluations/pending', [EvaluationController::class, 'pending']);
        Route::get('/evaluations/submitted', [EvaluationController::class, 'submitted']);
        Route::post('/evaluations/submit', [EvaluationController::class, 'submit']);
        Route::post('/evaluations', [EvaluationController::class, 'submit']);
        Route::post('/evaluations/sync', [EvaluationController::class, 'sync']);
        Route::get('/results/me', [ReportController::class, 'me']);
        Route::get('/reports/instructor/{id}', [ReportController::class, 'instructor']);
        Route::get('/reports/department/{id}', [ReportController::class, 'department']);
        Route::middleware('role:admin')->get('/reports/export', [ReportController::class, 'export']);

        Route::prefix('files')->group(function () {
            Route::post('/upload', [FileController::class, 'upload']);
            Route::get('/inbox', [FileController::class, 'inbox']);
            Route::get('/sent', [FileController::class, 'sent']);
            Route::get('/{id}/download', [FileController::class, 'download'])->whereNumber('id');
            Route::delete('/{id}', [FileController::class, 'destroy'])->whereNumber('id');
        });

        Route::middleware('role:admin,department_head')->group(function () {
            Route::post('/criteria', [CriterionController::class, 'store']);
        });

        Route::middleware('role:admin')->prefix('admin')->group(function () {
            Route::get('/users', [AdminController::class, 'users']);
            Route::post('/users', [AdminController::class, 'createUser']);
            Route::put('/users/{id}', [AdminController::class, 'updateUser'])->whereNumber('id');
            Route::delete('/users/{id}', [AdminController::class, 'deactivateUser'])->whereNumber('id');
            Route::get('/colleges', [AdminController::class, 'colleges']);
            Route::get('/departments', [AdminController::class, 'departments']);
            Route::post('/departments', [AdminController::class, 'createDepartment']);
            Route::put('/departments/{id}', [AdminController::class, 'updateDepartment'])->whereNumber('id');
            Route::get('/courses', [AdminController::class, 'courses']);
            Route::post('/courses', [AdminController::class, 'createCourse']);
            Route::put('/courses/{id}', [AdminController::class, 'updateCourse'])->whereNumber('id');
            Route::get('/assignments', [AdminController::class, 'assignments']);
            Route::post('/assignments', [AdminController::class, 'createAssignment']);
            Route::get('/enrollments', [AdminController::class, 'enrollments']);
            Route::post('/enrollments', [AdminController::class, 'createEnrollment']);
            Route::get('/criteria/categories', [CriterionController::class, 'categories']);
            Route::post('/criteria/categories', [CriterionController::class, 'storeCategory']);
            Route::put('/criteria/categories/{id}', [CriterionController::class, 'updateCategory'])->whereNumber('id');
            Route::put('/criteria/{id}', [CriterionController::class, 'update'])->whereNumber('id');
            Route::get('/periods', [AdminController::class, 'periods']);
            Route::post('/periods', [AdminController::class, 'createPeriod']);
            Route::post('/periods/{id}/open', fn (int $id, AdminController $controller) => $controller->setPeriodStatus($id, 'open'))->whereNumber('id');
            Route::post('/periods/{id}/close', fn (int $id, AdminController $controller) => $controller->setPeriodStatus($id, 'closed'))->whereNumber('id');
            Route::post('/periods/{id}/publish', fn (int $id, AdminController $controller) => $controller->setPeriodStatus($id, 'published'))->whereNumber('id');
            Route::get('/participation', [AdminController::class, 'participation']);
            Route::get('/audit-logs', [AdminController::class, 'auditLogs']);
            Route::get('/evaluation-ratings', [AdminController::class, 'evaluationRatings']);
        });
    });
});
