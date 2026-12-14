/// Tracks runtime rebuild, cache, pagination, and search performance metrics.
class PerfMetricsTracker {
  int notePageRebuilds = 0;
  int noteCardBuilds = 0;
  int swrCacheHits = 0;
  int swrNetworkRefreshes = 0;
  int lastSearchMicros = 0;
  bool usedIsolateCompute = false;
  int loadedNotesCount = 0;

  void recordNotePageRebuild() => notePageRebuilds++;

  void recordNoteCardBuild() => noteCardBuilds++;

  void recordSwrCacheHit() => swrCacheHits++;

  void recordSwrNetworkRefresh() => swrNetworkRefreshes++;

  void recordSearchDuration(int micros, {required bool isolate}) {
    lastSearchMicros = micros;
    usedIsolateCompute = isolate;
  }

  void setLoadedNotesCount(int count) {
    loadedNotesCount = count;
  }

  void reset() {
    notePageRebuilds = 0;
    noteCardBuilds = 0;
    swrCacheHits = 0;
    swrNetworkRefreshes = 0;
    lastSearchMicros = 0;
    usedIsolateCompute = false;
    loadedNotesCount = 0;
  }
}
