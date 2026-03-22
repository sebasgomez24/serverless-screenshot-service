<?php

return [

    'screenshot_disk' => env('SCREENSHOT_DISK', 'public'),

    'browsershot_timeout' => (int) env('BROWSERSHOT_TIMEOUT', 120),

    'chrome_path' => env('PUPPETEER_EXECUTABLE_PATH'),

    'browser_ws_endpoint' => env('BROWSER_WS_ENDPOINT', env('PUPPETEER_WS_ENDPOINT')),

    'node_binary' => env('NODE_BINARY'),

    'npm_binary' => env('NPM_BINARY'),

];
