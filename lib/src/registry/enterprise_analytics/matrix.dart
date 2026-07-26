import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/advanced_cartesian/line_area/line_area_variants.dart'
    as line;
import '../../charts/enterprise_analytics/core.dart' as enterprise;

const Set<ChartType> tenunProEnterpriseMatrixTypes = {
  ChartType.heatmap,
  ChartType.sparklineMatrix,
};

final tenunProHeatmapRegistration = ChartRegistration(
  type: ChartType.heatmap,
  typeString: 'heatmap',
  fromJson: enterprise.HeatmapChartConfig.fromJson,
  description: 'Heatmap chart',
  tags: const ['matrix', 'heatmap', 'enterprise', 'pro'],
);

final tenunProSparklineMatrixRegistration = ChartRegistration(
  type: ChartType.sparklineMatrix,
  typeString: 'sparklinematrix',
  aliases: const ['minilines', 'kpigrid'],
  fromJson: line.SparklineMatrixConfig.fromJson,
  description: 'Sparkline matrix chart',
  tags: const ['matrix', 'sparkline', 'enterprise', 'pro'],
);

final tenunProEnterpriseMatrixChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProHeatmapRegistration,
      tenunProSparklineMatrixRegistration,
    ]);

final tenunProEnterpriseMatrixChartsBundle = RegistrationBundle(
  name: 'tenun_pro_enterprise_matrix',
  description: 'Commercial heatmap and sparkline matrix chart registrations.',
  registrations: tenunProEnterpriseMatrixChartRegistrations,
);
