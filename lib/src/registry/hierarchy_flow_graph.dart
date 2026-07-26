import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import 'hierarchy_flow_graph/flow.dart' as flow;
import 'hierarchy_flow_graph/graph.dart' as graph;
import 'hierarchy_flow_graph/hierarchy.dart' as hierarchy;

export 'hierarchy_flow_graph/flow.dart';
export 'hierarchy_flow_graph/graph.dart';
export 'hierarchy_flow_graph/hierarchy.dart';

const Set<ChartType> tenunProHierarchyFlowGraphTypes = {
  ...hierarchy.tenunProHierarchyTypes,
  ...flow.tenunProFlowTypes,
  ...graph.tenunProGraphTypes,
};

final tenunProHierarchyFlowGraphChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      ...hierarchy.tenunProHierarchyChartRegistrations,
      ...flow.tenunProFlowChartRegistrations,
      ...graph.tenunProGraphChartRegistrations,
    ]);
