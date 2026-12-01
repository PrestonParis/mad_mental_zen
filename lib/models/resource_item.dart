class ResourceItem {
  const ResourceItem({
    required this.id,
    required this.title,
    required this.category,
    required this.summary,
    required this.source,
    required this.url,
  });

  final String id;
  final String title;

  /// crisis | sleep | stress | connection | mindfulness
  final String category;
  final String summary;
  final String source;
  final String url;

  static const categories = ['crisis', 'sleep', 'stress', 'connection', 'mindfulness'];

  Map<String, dynamic> toMap() => {
        'title': title,
        'category': category,
        'summary': summary,
        'source': source,
        'url': url,
      };

  factory ResourceItem.fromMap(String id, Map<String, dynamic> m) => ResourceItem(
        id: id,
        title: m['title'] as String? ?? '',
        category: m['category'] as String? ?? 'mindfulness',
        summary: m['summary'] as String? ?? '',
        source: m['source'] as String? ?? '',
        url: m['url'] as String? ?? '',
      );
}

/// Curated defaults. Shown when the Firestore collection is empty or
/// unreachable, and published to Firestore by an admin account.
const List<ResourceItem> kDefaultResources = [
  ResourceItem(
    id: 'crisis-988',
    title: '988 Suicide & Crisis Lifeline',
    category: 'crisis',
    summary: 'Free, confidential support 24/7 in the US. Call or text 988, or chat online.',
    source: '988lifeline.org (SAMHSA)',
    url: 'https://988lifeline.org',
  ),
  ResourceItem(
    id: 'crisis-text',
    title: 'Crisis Text Line',
    category: 'crisis',
    summary: 'Text HOME to 741741 to reach a trained crisis counselor (US).',
    source: 'crisistextline.org',
    url: 'https://www.crisistextline.org',
  ),
  ResourceItem(
    id: 'gsu-counseling',
    title: 'GSU Counseling & Testing Center',
    category: 'crisis',
    summary: 'Counseling services for Georgia State students, including same-day support.',
    source: 'counseling.gsu.edu',
    url: 'https://counseling.gsu.edu',
  ),
  ResourceItem(
    id: 'sleep-cdc',
    title: 'Tips for Better Sleep',
    category: 'sleep',
    summary: 'Consistent schedule, a dark quiet room, and fewer screens before bed.',
    source: 'CDC',
    url: 'https://www.cdc.gov/sleep/about/index.html',
  ),
  ResourceItem(
    id: 'stress-nimh',
    title: 'I\'m So Stressed Out! Fact Sheet',
    category: 'stress',
    summary: 'How stress differs from anxiety and practical ways to cope.',
    source: 'National Institute of Mental Health',
    url: 'https://www.nimh.nih.gov/health/publications/so-stressed-out-fact-sheet',
  ),
  ResourceItem(
    id: 'connection-cdc',
    title: 'Social Connection',
    category: 'connection',
    summary: 'Why connection matters for health and ideas for building it.',
    source: 'CDC',
    url: 'https://www.cdc.gov/social-connectedness/',
  ),
  ResourceItem(
    id: 'mindful-nccih',
    title: 'Meditation and Mindfulness: What You Need To Know',
    category: 'mindfulness',
    summary: 'An evidence-based overview of mindfulness practices.',
    source: 'NIH NCCIH',
    url: 'https://www.nccih.nih.gov/health/meditation-and-mindfulness-what-you-need-to-know',
  ),
];
