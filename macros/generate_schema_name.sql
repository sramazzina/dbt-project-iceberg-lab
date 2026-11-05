{#-
  Use the custom schema name as it is.

  By default dbt names a custom schema "<target schema>_<custom schema>"
  (for example "skeleton_skeleton_marts"). This macro returns the custom schema
  ("skeleton_marts"), or the target schema when the model has no custom schema.
  In Spark a schema is an Iceberg namespace of the default catalog of the session.
-#}
{% macro generate_schema_name(custom_schema_name, node) -%}
  {%- if custom_schema_name is none -%}
    {{ target.schema }}
  {%- else -%}
    {{ custom_schema_name | trim }}
  {%- endif -%}
{%- endmacro %}
