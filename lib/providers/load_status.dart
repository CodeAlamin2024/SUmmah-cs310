/// Where a provider's data is: still loading, ready to show, or failed.
/// Every screen that shows data handles all three (plus "ready but empty").
enum LoadStatus { loading, ready, error }
