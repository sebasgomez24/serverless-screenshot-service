<?php

use App\Http\Controllers\Api\ScreenshotController;
use Illuminate\Support\Facades\Route;

Route::post('/screenshots', [ScreenshotController::class, 'store']);
Route::get('/screenshots/{screenshot_job}', [ScreenshotController::class, 'show']);
