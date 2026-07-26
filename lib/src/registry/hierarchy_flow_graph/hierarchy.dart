import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/hierarchy_flow_graph/hierarchy.dart' as hierarchy;

const Set<ChartType> tenunProHierarchyTypes = {
  ChartType.treemap,
  ChartType.sunburst,
};

final tenunProTreemapRegistration = ChartRegistration(
  type: ChartType.treemap,
  typeString: 'treemap',
  fromJson: hierarchy.TreemapChartConfig.fromJson,
  description: 'Treemap chart',
  tags: const ['hierarchical', 'advanced', 'pro'],
);

final tenunProSunburstRegistration = ChartRegistration(
  type: ChartType.sunburst,
  typeString: 'sunburst',
  fromJson: hierarchy.SunburstChartConfig.fromJson,
  description: 'Sunburst chart',
  tags: const ['hierarchical', 'pro'],
);

final tenunProHierarchyChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProTreemapRegistration,
      tenunProSunburstRegistration,
    ]);

final tenunProHierarchyChartsBundle = RegistrationBundle(
  name: 'tenun_pro_hierarchy',
  description: 'Commercial treemap and sunburst hierarchy registrations.',
  registrations: tenunProHierarchyChartRegistrations,
);
