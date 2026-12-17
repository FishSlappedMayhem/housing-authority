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
{{- with .Values.workspace.nodeSelector }}
  nodeSelector:
{{ toYaml . | indent 4 }}
{{- end }}
{{- with .Values.workspace.tolerations }}
  tolerations:
{{ toYaml . | indent 4 }}
{{- end }}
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
