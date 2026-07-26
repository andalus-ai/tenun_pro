import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import 'business_ai_ml/ai_ml.dart' as ai_ml;
import 'business_ai_ml/business_metrics.dart' as metrics;

export 'business_ai_ml/ai_ml.dart';
export 'business_ai_ml/business_metrics.dart';

const Set<ChartType> tenunProBusinessAiMlTypes = {
  ...metrics.tenunProBusinessMetricTypes,
  ...ai_ml.tenunProAiMlTypes,
};

final tenunProBusinessAiMlRegistrationBundles =
    List<RegistrationBundle>.unmodifiable([
      metrics.tenunProBusinessMetricChartsBundle,
      ai_ml.tenunProAiMlChartsBundle,
    ]);

final tenunProBusinessAiMlChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      ...metrics.tenunProBusinessMetricChartRegistrations,
      ...ai_ml.tenunProAiMlChartRegistrations,
    ]);
