import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/business_ai_ml/business_metrics.dart' as metrics;

const Set<ChartType> tenunProBusinessMetricTypes = {
  ChartType.sCurve,
  ChartType.pareto,
  ChartType.indicator,
};

final tenunProSCurveRegistration = ChartRegistration(
  type: ChartType.sCurve,
  typeString: 'sCurve',
  aliases: const ['progress_curve', 'project_curve'],
  fromJson: metrics.SCurveChartConfig.fromJson,
  description: 'S-Curve chart for project progress tracking.',
  tags: const ['business', 'project', 'pro'],
);

final tenunProParetoRegistration = ChartRegistration(
  type: ChartType.pareto,
  typeString: 'pareto',
  fromJson: metrics.ParetoChartConfig.fromJson,
  description: 'Pareto chart (80/20 rule).',
  tags: const ['business', 'statistical', 'pro'],
);

final tenunProIndicatorRegistration = ChartRegistration(
  type: ChartType.indicator,
  typeString: 'indicator',
  aliases: const ['kpi_tile', 'stat'],
  fromJson: metrics.IndicatorChartConfig.fromJson,
  description: 'KPI indicator chart.',
  tags: const ['business', 'dashboard', 'pro'],
);

final tenunProBusinessMetricChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProSCurveRegistration,
      tenunProParetoRegistration,
      tenunProIndicatorRegistration,
    ]);

final tenunProBusinessMetricChartsBundle = RegistrationBundle(
  name: 'tenun_pro_business_metrics',
  description: 'Commercial KPI, Pareto, and S-Curve business charts.',
  registrations: tenunProBusinessMetricChartRegistrations,
);
