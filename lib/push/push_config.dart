/// The reminder service (the Cloudflare Worker in `server/`) and the public
/// half of its push signing key. Both are safe to ship in the app.
const kReminderApi = 'https://office-days-reminder.kharcha-ea.workers.dev';
const kVapidPublicKey =
    'BFyJQuetQI1Rsc3NjHOboJOA9EcWmh76x4yawoLXo-9rorbh0RIfnQ0W9E4hzEGy3TW1xZZfIgzIoonSJqtwmiA';
