// Test-only Kubernetes fixtures for app-stern. The application never imports
// this module; the deterministic tests use it to build pod objects, watch
// events and an in-memory transport that records every request.
module SternFixtures
    to container_specs(names)
        set container_specs__out to []
        for each container_specs__name in names
            set container_specs__out to push(container_specs__out, {name: container_specs__name, image: container_specs__name + ":latest"})
        end
        give back container_specs__out
    end
    to pod_full(name, uid, namespace, containers, init_containers, labels)
        give back {metadata: {name: name, namespace: namespace, uid: uid, resourceVersion: "1", labels: labels}, spec: {nodeName: "node-1", containers: container_specs(containers), initContainers: container_specs(init_containers)}, status: {phase: "Running"}}
    end
    to pod(name, uid, namespace, containers)
        give back pod_full(name, uid, namespace, containers, [], {})
    end
    to pod_list(pods, resource_version)
        give back {kind: "PodList", apiVersion: "v1", metadata: {resourceVersion: resource_version}, items: pods}
    end
    to event_line(event_type, pod_object, resource_version)
        set event_line__pod to {metadata: {name: pod_object.metadata.name, namespace: pod_object.metadata.namespace, uid: pod_object.metadata.uid, resourceVersion: resource_version, labels: pod_object.metadata.labels}, spec: pod_object.spec, status: pod_object.status}
        give back "{\"type\":\"" + event_type + "\",\"object\":" + json.stringify(event_line__pod) + "}\n"
    end
    to pod_list_body(pods, resource_version)
        give back json.stringify(pod_list(pods, resource_version))
    end
    to log_item(namespace, pod_name, container, bodies, repeat_last)
        give back {key: namespace + "/" + pod_name + "/" + container, bodies: bodies, body_index: 0, repeat_last: repeat_last}
    end
    to memory(list_responses, watch_responses, logs)
        give back {kind: "memory", list: list_responses, watch: watch_responses, logs: logs, calls: [], list_index: 0, watch_index: 0}
    end
    to run(arguments, memory_transport)
        import stern_core
        give back stern_core.stern_run_cli(arguments, memory_transport, 1700000000)
    end
    export all
end
