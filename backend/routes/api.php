<?php

use App\Http\Controllers\Auth\AuthController;
use App\Http\Controllers\Auth\VerificationController;
use App\Http\Controllers\BackupController;
use App\Http\Controllers\ConfigController;
use App\Http\Controllers\MeController;
use App\Http\Controllers\TelemetryController;
use Illuminate\Support\Facades\Route;

Route::get('auth/config', [VerificationController::class, 'config']);
Route::get('auth/whatsapp/status/{id}', [VerificationController::class, 'whatsappStatus'])->middleware('throttle:otp-poll');
Route::get('webhook/whatsapp', [VerificationController::class, 'webhookVerify']);
Route::post('webhook/whatsapp', [VerificationController::class, 'webhook']);

Route::middleware('throttle:public')->group(function () {
    Route::post('auth/check', [AuthController::class, 'check']);
    Route::post('auth/register', [AuthController::class, 'register']);
    Route::post('auth/login', [AuthController::class, 'login']);
    Route::post('auth/whatsapp/init', [VerificationController::class, 'whatsappInit'])->middleware('throttle:otp-send');
    Route::post('auth/whatsapp/simulate', [VerificationController::class, 'simulate']);
    Route::post('auth/sms/send', [VerificationController::class, 'smsSend'])->middleware('throttle:otp-send');
    Route::post('auth/sms/verify', [VerificationController::class, 'smsVerify'])->middleware('throttle:otp-verify');
});

Route::middleware(['auth:sanctum', 'touch.device', 'throttle:user'])->group(function () {
    Route::post('auth/logout', [AuthController::class, 'logout']);
    Route::post('auth/pin', [AuthController::class, 'changePin']);
    Route::get('me', [MeController::class, 'show']);
    Route::patch('me', [MeController::class, 'update']);
    Route::delete('me', [MeController::class, 'destroy']);
    Route::get('config', [ConfigController::class, 'show']);
    Route::post('backups', [BackupController::class, 'store']);
    Route::get('backups/latest', [BackupController::class, 'latest']);
    Route::get('backups/{id}/file', [BackupController::class, 'file']);
    Route::post('events', [TelemetryController::class, 'events']);
    Route::post('answers', [TelemetryController::class, 'answers']);
    Route::post('errors', [TelemetryController::class, 'errors']);
});
