<?php

namespace Tests\Feature;

use App\Jobs\CaptureScreenshotJob;
use App\Models\ScreenshotJob;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Queue;
use Tests\TestCase;

class ScreenshotApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_store_dispatches_job_and_returns_accepted(): void
    {
        Queue::fake();

        $response = $this->postJson('/api/screenshots', [
            'url' => 'https://example.com',
        ]);

        $response->assertStatus(202);
        $response->assertJsonPath('data.status', 'pending');
        $response->assertJsonPath('data.url', 'https://example.com');
        $this->assertNotNull($response->json('data.id'));

        Queue::assertPushed(CaptureScreenshotJob::class, 1);
    }

    public function test_store_validates_url(): void
    {
        $response = $this->postJson('/api/screenshots', [
            'url' => 'not-a-url',
        ]);

        $response->assertStatus(422);
    }

    public function test_show_returns_job_status(): void
    {
        $job = ScreenshotJob::query()->create([
            'uuid' => 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
            'url' => 'https://example.com',
            'status' => ScreenshotJob::STATUS_PENDING,
        ]);

        $response = $this->getJson('/api/screenshots/'.$job->uuid);

        $response->assertOk();
        $response->assertJsonPath('data.id', $job->uuid);
        $response->assertJsonPath('data.status', 'pending');
    }
}
