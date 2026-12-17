{{- define "ha.labels" -}}
app.kubernetes.io/name: housing-authority
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "ha.claim" -}}
{{ .Values.shared.existingClaim | default (printf "%s-shared" .Release.Name) }}
{{- end }}

{{- define "ha.envSecret" -}}
{{ .Values.existingSecrets.env | default (printf "%s-env" .Release.Name) }}
{{- end }}

{{- define "ha.pullSecrets" -}}
imagePullSecrets:
  - name: {{ .Values.existingSecrets.registry | default (printf "%s-registry" .Release.Name) }}
{{- end }}

{{/* nodeSelector as the launcher's KEY=VALUE,KEY=VALUE. */}}
{{- define "ha.nodeSelector" -}}
{{- $pairs := list }}
{{- range $key, $value := .Values.workspace.nodeSelector }}
{{- $pairs = append $pairs (printf "%s=%s" $key (toString $value)) }}
{{- end }}
{{- join "," $pairs }}
{{- end }}

{{- define "ha.scheduling" -}}
nodeSelector: {{ .Values.workspace.nodeSelector | toJson }}
tolerations: {{ .Values.workspace.tolerations | toJson }}
{{- end }}

{{/* Template the launcher merges into every workspace pod. */}}
{{- define "ha.podTemplate" -}}
apiVersion: v1
kind: Pod
metadata:
  labels:
    housing-authority/workspace: "true"
spec:
  restartPolicy: Never
{{ include "ha.pullSecrets" . | indent 2 }}
{{- include "ha.scheduling" . | nindent 2 }}
  containers:
    - name: {{ .Values.launcher.containerName }}
      env:
        # Keeps .claude.json on the shared volume with everything else.
        - name: CLAUDE_CONFIG_DIR
          value: {{ .Values.workspace.home }}/.claude
      envFrom:
        - secretRef:
            name: {{ include "ha.envSecret" . }}
{{- with .Values.workspace.resources }}
      resources:
{{ toYaml . | indent 8 }}
{{- end }}
      volumeMounts:
        - name: shared
          mountPath: {{ .Values.workspace.home }}/.claude
          subPath: claude
{{- range .Values.shared.dotfiles }}
        - name: shared
          mountPath: {{ $.Values.workspace.home }}/{{ . }}
          subPath: dotfiles/{{ . }}
{{- end }}
  volumes:
    - name: shared
      persistentVolumeClaim:
        claimName: {{ include "ha.claim" . }}
{{- end }}
