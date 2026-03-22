<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreScreenshotRequest;
use App\Jobs\CaptureScreenshotJob;
use App\Models\ScreenshotJob;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class ScreenshotController extends Controller
{
    public function store(StoreScreenshotRequest $request): JsonResponse
    {
        $job = ScreenshotJob::query()->create([
            'uuid' => (string) Str::uuid(),
            'url' => $request->validated('url'),
            'status' => ScreenshotJob::STATUS_PENDING,
        ]);

        CaptureScreenshotJob::dispatch($job->id);

        return response()->json([
            'data' => $this->jobPayload($job->fresh()),
        ], JsonResponse::HTTP_ACCEPTED);
    }

    public function show(ScreenshotJob $screenshotJob): JsonResponse
    {
        return response()->json([
            'data' => $this->jobPayload($screenshotJob),
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function jobPayload(ScreenshotJob $job): array
    {
        $base = [
            'id' => $job->uuid,
            'url' => $job->url,
            'status' => $job->status,
            'error' => $job->error_message,
            'created_at' => $job->created_at?->toIso8601String(),
            'completed_at' => $job->completed_at?->toIso8601String(),
        ];

        if ($job->status !== ScreenshotJob::STATUS_COMPLETED || ! $job->result_path) {
            $base['result_url'] = null;

            return $base;
        }

        $base['result_url'] = $this->resultUrl($job);

        return $base;
    }

    private function resultUrl(ScreenshotJob $job): ?string
    {
        $disk = $job->result_disk;
        $path = $job->result_path;

        if (! is_string($disk) || ! is_string($path)) {
            return null;
        }

        try {
            if ($disk === 's3') {
                return Storage::disk($disk)->temporaryUrl($path, now()->addHour());
            }

            return Storage::disk($disk)->url($path);
        } catch (\Throwable) {
            return null;
        }
    }
}
