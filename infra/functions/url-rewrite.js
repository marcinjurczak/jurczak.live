// CloudFront Function (runtime: cloudfront-js-2.0) — Always Free up to 2M invocations/month.
// 1. Redirects /cv and /cv/ to the dedicated GitHub Pages custom domain (cv.jurczak.site).
// 2. Rewrites clean extensionless URLs (e.g. /blog/homelab -> /blog/homelab.html)
//    and directory paths (e.g. /blog/ -> /blog/index.html) before S3 origin lookup.
function handler(event) {
  var request = event.request;
  var uri = request.uri;

  if (uri === '/cv' || uri === '/cv/') {
    return {
      statusCode: 302,
      statusDescription: 'Found',
      headers: {
        location: { value: 'https://cv.jurczak.site/' },
        'cache-control': { value: 'public, max-age=300' },
      },
    };
  }

  if (uri.endsWith('/')) {
    request.uri += 'index.html';
  } else if (!uri.includes('.')) {
    request.uri += '.html';
  }

  return request;
}
