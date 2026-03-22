<?php

namespace App\Jobs;

use App\Models\ScreenshotJob;
use App\Support\BrowsershotFactory;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Storage;
use Throwable;

class CaptureScreenshotJob implements ShouldQueue
{
    use Queueable;

    public int $timeout = 300;

    public int $tries = 1;

    public function __construct(
        public int $screenshotJobId,
    ) {}

    public function handle(): void
    {
        /** @var ScreenshotJob $record */
        $record = ScreenshotJob::query()->findOrFail($this->screenshotJobId);

        $record->update(['status' => ScreenshotJob::STATUS_PROCESSING]);

        $tmpPath = rtrim(sys_get_temp_dir(), DIRECTORY_SEPARATOR)
            .DIRECTORY_SEPARATOR
            .'kodak_'
            .uniqid('', true)
            .'.png';

        try {
            BrowsershotFactory::forUrl($record->url)->save($tmpPath);

            $disk = (string) config('kodak.screenshot_disk', 'public');
            $path = 'screenshots/'.$record->uuid.'.png';

            Storage::disk($disk)->put($path, file_get_contents($tmpPath) ?: '');

            $record->update([
                'status' => ScreenshotJob::STATUS_COMPLETED,
                'result_disk' => $disk,
                'result_path' => $path,
                'error_message' => null,
                'completed_at' => now(),
            ]);
        } catch (Throwable $e) {
            $record->update([
                'status' => ScreenshotJob::STATUS_FAILED,
                'error_message' => $e->getMessage(),
                'completed_at' => now(),
            ]);
        } finally {
            if (is_file($tmpPath)) {
                @unlink($tmpPath);
            }
        }
    }

    public function failed(?Throwable $exception): void
    {
        ScreenshotJob::query()->whereKey($this->screenshotJobId)->update([
            'status' => ScreenshotJob::STATUS_FAILED,
            'error_message' => $exception?->getMessage() ?? 'Job failed',
            'completed_at' => now(),
        ]);
    }
}
