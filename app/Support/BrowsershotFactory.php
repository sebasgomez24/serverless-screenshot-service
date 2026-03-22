<?php

namespace App\Support;

use Spatie\Browsershot\Browsershot;

class BrowsershotFactory
{
    public static function forUrl(string $url): Browsershot
    {
        $timeout = (int) config('kodak.browsershot_timeout', 120);

        $browsershot = Browsershot::url($url)
            ->timeout($timeout)
            ->windowSize(1280, 720)
            ->waitUntilNetworkIdle();

        if ($node = config('kodak.node_binary')) {
            $browsershot->setNodeBinary($node);
        }

        if ($npm = config('kodak.npm_binary')) {
            $browsershot->setNpmBinary($npm);
        }

        $ws = config('kodak.browser_ws_endpoint');
        if (is_string($ws) && $ws !== '') {
            $browsershot->setWSEndpoint($ws);

            return $browsershot;
        }

        $browsershot->noSandbox();

        $chrome = config('kodak.chrome_path');
        if (is_string($chrome) && $chrome !== '') {
            $browsershot->setChromePath($chrome);
        }

        $extra = self::chromiumArgsFromEnv((string) env('PUPPETEER_ARGS', 'disable-setuid-sandbox'));
        if ($extra !== []) {
            $browsershot->addChromiumArguments(array_values($extra));
        }

        return $browsershot;
    }

    /**
     * @return list<string>
     */
    private static function chromiumArgsFromEnv(string $raw): array
    {
        $raw = trim($raw);
        if ($raw === '') {
            return [];
        }

        $parts = preg_split('/\s+/', $raw) ?: [];
        $out = [];
        foreach ($parts as $p) {
            $p = ltrim((string) $p, '-');
            if ($p !== '') {
                $out[] = $p;
            }
        }

        return $out;
    }
}
