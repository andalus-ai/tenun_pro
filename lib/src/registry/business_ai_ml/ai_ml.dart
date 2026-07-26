import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/business_ai_ml/ai_ml.dart' as ai_ml;

const Set<ChartType> tenunProAiMlTypes = {
  ChartType.confusionMatrix,
  ChartType.rocCurve,
};

final tenunProConfusionMatrixRegistration = ChartRegistration(
  type: ChartType.confusionMatrix,
  typeString: 'confusionMatrix',
  aliases: const ['cm'],
  fromJson: ai_ml.ConfusionMatrixChartConfig.fromJson,
  description: 'Confusion Matrix for model evaluation.',
  tags: const ['ai', 'ml', 'statistical', 'pro'],
);

final tenunProRocCurveRegistration = ChartRegistration(
  type: ChartType.rocCurve,
  typeString: 'rocCurve',
  aliases: const ['roc'],
  fromJson: ai_ml.ROCCurveChartConfig.fromJson,
  description: 'ROC Curve for binary classifiers.',
  tags: const ['ai', 'ml', 'statistical', 'pro'],
);

final tenunProAiMlChartRegistrations = List<ChartRegistration>.unmodifiable([
  tenunProConfusionMatrixRegistration,
  tenunProRocCurveRegistration,
]);

final tenunProAiMlChartsBundle = RegistrationBundle(
  name: 'tenun_pro_ai_ml',
  description: 'Commercial AI/ML evaluation charts.',
  registrations: tenunProAiMlChartRegistrations,
);
