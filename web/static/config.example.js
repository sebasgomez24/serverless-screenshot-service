/**
 * Copy to config.js and set URLs from CloudFormation stack outputs.
 * CaptureFunctionUrl -> API base (Lambda Function URL, include trailing slash if your client expects it).
 * CloudFrontDomainName -> site + screenshots: https://<domain>/
 */
window.KODAK_API_BASE =
  "https://xxxxxxxx.lambda-url.us-east-1.on.aws/";
window.KODAK_CDN_BASE = "https://dxxxxxxxxxxxx.cloudfront.net/";
