import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import 'registry/advanced_cartesian.dart' as advanced_cartesian;
import 'registry/advanced_pie_radial.dart' as advanced_pie_radial;
import 'registry/business_ai_ml.dart' as business_ai_ml;
import 'registry/enterprise_analytics.dart' as enterprise_analytics;
import 'registry/financial.dart' as financial;
import 'registry/hierarchy_flow_graph.dart' as hierarchy_flow_graph;

class TenunProCatalogSection {
  const TenunProCatalogSection({
    required this.id,
    required this.label,
    required this.description,
    required this.registrations,
  });

  final String id;
  final String label;
  final String description;
  final Iterable<ChartRegistration> registrations;

  List<ChartRegistration> get registrationList {
    return List.unmodifiable(registrations);
  }

  Set<ChartType> get chartTypes {
    return {for (final registration in registrations) registration.type};
  }
}

final tenunProCatalogSections = [
  TenunProCatalogSection(
    id: 'advanced-cartesian',
    label: 'Advanced Cartesian',
    description:
        'Higher-value Cartesian variants such as histograms, confidence bands, '
        'real-time series, large-scale area, lollipop, ridgeline, and '
        'interactive brush charts.',
    registrations:
        advanced_cartesian.tenunProAdvancedCartesianChartRegistrations,
  ),
  TenunProCatalogSection(
    id: 'advanced-pie-radial',
    label: 'Advanced Pie and Radial',
    description:
        'Radial, polar, gauge, rose, nested pie, partition pie, and rich-label '
        'pie surfaces for executive dashboards.',
    registrations:
        advanced_pie_radial.tenunProAdvancedPieRadialChartRegistrations,
  ),
  TenunProCatalogSection(
    id: 'financial',
    label: 'Financial',
    description: 'Candlestick, OHLC, and trading chart registrations.',
    registrations: financial.tenunProFinancialChartRegistrations,
  ),
  TenunProCatalogSection(
    id: 'enterprise-analytics',
    label: 'Enterprise Analytics',
    description:
        'Matrix, calendar, geospatial, statistical, and operational analytics '
        'for business and data-heavy dashboards.',
    registrations:
        enterprise_analytics.tenunProEnterpriseAnalyticsChartRegistrations,
  ),
  TenunProCatalogSection(
    id: 'hierarchy-flow-graph',
    label: 'Hierarchy, Flow, and Graph',
    description:
        'Treemap, sunburst, icicle, Sankey, alluvial, chord, graph, and '
        'word-cloud families for relationships and portfolio structures.',
    registrations:
        hierarchy_flow_graph.tenunProHierarchyFlowGraphChartRegistrations,
  ),
  TenunProCatalogSection(
    id: 'business-ai-ml',
    label: 'Business and AI/ML',
    description:
        'Pareto, indicator, S-curve, confusion matrix, and ROC chart '
        'registrations for commercial analytics products.',
    registrations: business_ai_ml.tenunProBusinessAiMlChartRegistrations,
  ),
];

TenunProCatalogSection get tenunProAdvancedCartesianCatalogSection {
  return tenunProCatalogSectionById('advanced-cartesian');
}

TenunProCatalogSection get tenunProAdvancedPieRadialCatalogSection {
  return tenunProCatalogSectionById('advanced-pie-radial');
}

TenunProCatalogSection get tenunProFinancialCatalogSection {
  return tenunProCatalogSectionById('financial');
}

TenunProCatalogSection get tenunProEnterpriseAnalyticsCatalogSection {
  return tenunProCatalogSectionById('enterprise-analytics');
}

TenunProCatalogSection get tenunProHierarchyFlowGraphCatalogSection {
  return tenunProCatalogSectionById('hierarchy-flow-graph');
}

TenunProCatalogSection get tenunProBusinessAiMlCatalogSection {
  return tenunProCatalogSectionById('business-ai-ml');
}

List<ChartRegistration> get tenunProCatalogRegistrations {
  final seen = <ChartType>{};
  final registrations = <ChartRegistration>[];

  for (final section in tenunProCatalogSections) {
    for (final registration in section.registrations) {
      if (seen.add(registration.type)) {
        registrations.add(registration);
      }
    }
  }

  return List.unmodifiable(registrations);
}

TenunProCatalogSection tenunProCatalogSectionById(String id) {
  for (final section in tenunProCatalogSections) {
    if (section.id == id) {
      return section;
    }
  }

  throw ArgumentError.value(id, 'id', 'Unknown Tenun Pro catalog section.');
}

List<ChartRegistration> tenunProCatalogRegistrationsForSectionIds(
  Iterable<String> sectionIds,
) {
  final seen = <ChartType>{};
  final registrations = <ChartRegistration>[];

  for (final sectionId in sectionIds) {
    for (final registration in tenunProCatalogSectionById(
      sectionId,
    ).registrations) {
      if (seen.add(registration.type)) {
        registrations.add(registration);
      }
    }
  }

  return List.unmodifiable(registrations);
}

Set<ChartType> get tenunProCatalogTypes {
  return {
    for (final registration in tenunProCatalogRegistrations) registration.type,
  };
}

TenunProCatalogSection? tenunProCatalogSectionForType(ChartType type) {
  final canonicalType = canonicalChartType(type);

  for (final section in tenunProCatalogSections) {
    if (section.chartTypes.contains(canonicalType)) {
      return section;
    }
  }

  return null;
}

bool isTenunProChartType(ChartType type) {
  return tenunProCatalogTypes.contains(canonicalChartType(type));
}

bool isTenunProCartesianRegistration(ChartRegistration registration) {
  return !{
    ChartType.bar,
    ChartType.stackedBar,
    ChartType.groupedBar,
    ChartType.horizontalBar,
    ChartType.stackedHorizontalBar,
    ChartType.line,
    ChartType.lineArea,
    ChartType.area,
    ChartType.stackedArea,
    ChartType.scatter,
  }.contains(registration.type);
}

bool isTenunProPieRegistration(ChartRegistration registration) {
  return !{ChartType.pie, ChartType.donut}.contains(registration.type);
}
