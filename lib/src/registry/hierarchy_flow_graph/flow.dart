import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart'
    as radial_network;
import '../../charts/hierarchy_flow_graph/flow.dart' as flow;

const Set<ChartType> tenunProFlowTypes = {
  ChartType.sankey,
  ChartType.funnel,
  ChartType.waterfall,
  ChartType.gantt,
  ChartType.timeline,
};

final tenunProFunnelRegistration = ChartRegistration(
  type: ChartType.funnel,
  typeString: 'funnel',
  aliases: const ['pyramid'],
  fromJson: flow.FunnelChartConfig.fromJson,
  description: 'Funnel chart',
  tags: const ['flow', 'pro'],
);

final tenunProSankeyRegistration = ChartRegistration(
  type: ChartType.sankey,
  typeString: 'sankey',
  fromJson: flow.SankeyChartConfig.fromJson,
  description: 'Sankey chart',
  tags: const ['flow', 'pro'],
);

final tenunProWaterfallRegistration = ChartRegistration(
  type: ChartType.waterfall,
  typeString: 'waterfall',
  fromJson: flow.WaterfallChartConfig.fromJson,
  description: 'Waterfall chart',
  tags: const ['flow', 'pro'],
);

final tenunProGanttRegistration = ChartRegistration(
  type: ChartType.gantt,
  typeString: 'gantt',
  fromJson: flow.GanttChartConfig.fromJson,
  description: 'Gantt chart',
  tags: const ['flow', 'timeline', 'pro'],
);

final tenunProTimelineRegistration = ChartRegistration(
  type: ChartType.timeline,
  typeString: 'timeline',
  fromJson: radial_network.TimelineChartConfig.fromJson,
  description: 'Timeline chart',
  tags: const ['flow', 'timeline', 'pro'],
);

final tenunProFlowChartRegistrations = List<ChartRegistration>.unmodifiable([
  tenunProFunnelRegistration,
  tenunProSankeyRegistration,
  tenunProWaterfallRegistration,
  tenunProGanttRegistration,
  tenunProTimelineRegistration,
]);

final tenunProFlowChartsBundle = RegistrationBundle(
  name: 'tenun_pro_flow',
  description: 'Commercial flow, funnel, timeline, and dependency charts.',
  registrations: tenunProFlowChartRegistrations,
);
