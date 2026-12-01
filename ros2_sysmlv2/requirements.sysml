library package ros2_sysmlv2_requirements {
    doc
    /* Requirements on a ROS2 system that ROS2 itself defines, and their
       verification.

       Each requirement definition states one property of a library
       element: the QoS compatibility of a topic connection, the deadline
       kept on a topic connection, the lifecycle state of a managed node,
       and the value of a declared parameter within its range. A robot
       model declares requirement usages on its own elements and sets each
       bound at the usage. Each verification definition verifies one of
       them, names how by the VerificationMethod metadata (analyze: on the
       model before code is generated; test: on the running ROS2 graph),
       and returns a verdict of the kind VerdictKind.

       The verdict of each verification is pass when every compared value
       meets the requirement, fail when one does not, inconclusive when a
       value it needs is open in the model or was not observed, or when the
       requirement does not apply to its subject, and error when the check
       could not be run. An open value never gives pass.

       Evaluation in Syside. Syside evaluates the rules of this package
       (DdsQoSCompatible, InIntegerRange, InFloatingPointRange) when every
       argument is bound, and reports a type error when a compared number
       is open. It does not carry the value bound to a requirement's
       subject into the subject's features, and an open value compared
       with == reads as false, so a tool that checks a requirement usage
       resolves the subject itself and evaluates the rule on the values it
       reads there. For the same reason no requirement here has an assume
       constraint: an assumption that read false on an open value would
       make the requirement hold. Where a requirement applies is stated in
       its doc.

       Ground truth sources:
         rmw_dds_common 3.1.1 (Jazzy), src/qos.cpp,
           qos_profile_check_compatible(), which rmw_fastrtps_cpp 8.4.5
           and rmw_cyclonedds_cpp 2.2.4 call;
         rmw_zenoh_cpp 0.2.13, src/rmw_qos.cpp and src/rmw_event.cpp;
         rmw/types.h (the QoS profile fields and the default durations);
         rmw/event.h (the deadline missed events);
         lifecycle_msgs/msg/State.msg and srv/GetState.srv;
         rcl_lifecycle/src/com_interface.c (the ~/get_state service);
         rcl_interfaces/msg/IntegerRange.msg and FloatingPointRange.msg;
         rclcpp/src/rclcpp/node_interfaces/node_parameters.cpp,
           __check_parameter_value_in_range() (Jazzy);
         rclpy/node.py, _apply_integer_range() and
           _apply_floating_point_range().

       Dependency: ros2_sysmlv2_foundation, ros2_sysmlv2_comm,
       ros2_sysmlv2_lifecycle, ros2_sysmlv2_params. */

    private import ScalarValues::*;
    private import RealFunctions::*;
    private import VerificationCases::*;
    private import ros2_sysmlv2_foundation::*;
    private import ros2_sysmlv2_comm::*;
    private import ros2_sysmlv2_lifecycle::*;
    private import ros2_sysmlv2_params::*;

    // ===============================================================
    // QoS compatibility of a topic connection
    // Source: rmw_dds_common/src/qos.cpp qos_profile_check_compatible()
    // ===============================================================

    constraint def DdsQoSCompatible {
        doc /* QoS compatibility of a publisher and a subscriber on the DDS
               middlewares, the rule of rmw_dds_common
               qos_profile_check_compatible(), which rmw_fastrtps_cpp and
               rmw_cyclonedds_cpp call. The pair is incompatible in each of
               these cases: a best effort publisher with a reliable
               subscriber, or a volatile publisher with a transient local
               subscriber (the two cases of QoSCompatible); a subscriber
               with a deadline and a publisher without one; a subscriber
               whose deadline is shorter than the publisher's; a publisher
               with automatic liveliness and a subscriber with manual by
               topic liveliness; a subscriber with a lease duration and a
               publisher without one; a subscriber whose lease duration is
               shorter than the publisher's. A duration of zero seconds and
               zero nanoseconds is the rmw default and means none
               (RMW_QOS_DEADLINE_DEFAULT and
               RMW_QOS_LIVELINESS_LEASE_DURATION_DEFAULT in rmw/types.h).
               Durations compare by seconds, then nanoseconds. Lifespan,
               history, and depth are not compared. A policy that defers to
               the middleware (system default, unknown, best available)
               makes no case above, as in QoSCompatible; rmw_dds_common
               reports system default and unknown policies as a warning
               only.

               On rmw_zenoh_cpp the two ends match whatever their profiles:
               its check reports no incompatibility. A false value there
               says that the pair would not connect on a DDS middleware.

               A deadline or lease duration that a profile leaves open is
               the rmw default. The library presets leave both open, and the
               rmw named profiles set both to the default. Syside reports a
               type error when it reaches an open duration, so it evaluates
               this rule only when the compared durations are bound; a tool
               puts the default in place of an open duration before it
               evaluates. A best available duration is resolved when the
               endpoint is created; written as its sentinel value it is
               compared as that number, as rmw_dds_common compares it. */
        in pubQoS : QoSProfile;
        in subQoS : QoSProfile;
        attribute pubDeadlineSet : Boolean =
            pubQoS.deadline.sec > 0 or pubQoS.deadline.nanosec > 0;
        attribute subDeadlineSet : Boolean =
            subQoS.deadline.sec > 0 or subQoS.deadline.nanosec > 0;
        attribute subDeadlineShorter : Boolean =
            subQoS.deadline.sec < pubQoS.deadline.sec
            or (subQoS.deadline.sec == pubQoS.deadline.sec
                and subQoS.deadline.nanosec < pubQoS.deadline.nanosec);
        attribute pubLeaseSet : Boolean =
            pubQoS.livelinessLeaseDuration.sec > 0
            or pubQoS.livelinessLeaseDuration.nanosec > 0;
        attribute subLeaseSet : Boolean =
            subQoS.livelinessLeaseDuration.sec > 0
            or subQoS.livelinessLeaseDuration.nanosec > 0;
        attribute subLeaseShorter : Boolean =
            subQoS.livelinessLeaseDuration.sec < pubQoS.livelinessLeaseDuration.sec
            or (subQoS.livelinessLeaseDuration.sec == pubQoS.livelinessLeaseDuration.sec
                and subQoS.livelinessLeaseDuration.nanosec < pubQoS.livelinessLeaseDuration.nanosec);
        QoSCompatible(pubQoS, subQoS)
        and not (not pubDeadlineSet and subDeadlineSet)
        and not (pubDeadlineSet and subDeadlineSet and subDeadlineShorter)
        and not (pubQoS.liveliness == LivelinessKind::Automatic
                 and subQoS.liveliness == LivelinessKind::ManualByTopic)
        and not (not pubLeaseSet and subLeaseSet)
        and not (pubLeaseSet and subLeaseSet and subLeaseShorter)
    }

    requirement def TopicQoSCompatibility {
        doc /* The publisher and the subscriber of a topic connection have
               compatible QoS profiles by the DDS rule, DdsQoSCompatible.
               rmw calls two profiles compatible when a publisher and a
               subscriber using them can communicate (rmw/qos_profiles.h),
               so a DDS middleware does not connect an incompatible pair and
               the subscriber receives nothing from that publisher. The rule
               is stated for DDS on every
               deployment; on rmw_zenoh_cpp a fail says that the model would
               not connect on DDS. */
        subject topic : TopicConnection;
        require constraint { DdsQoSCompatible(topic.pub.qos, topic.sub.qos) }
    }

    verification def TopicQoSCompatibilityVerification {
        doc /* Verifies TopicQoSCompatibility on the model, from the profiles
               the two ports declare, and on the running graph, from the
               profiles the middleware reports for the two observed
               endpoints (every middleware reports them, rmw_zenoh_cpp
               included). Inconclusive when the profile of either end is
               open in the model, or either endpoint is not observed. */
        subject topic : TopicConnection;
        objective {
            verify requirement compatibility : TopicQoSCompatibility;
        }
        metadata VerificationMethod {
            kind = (VerificationMethodKind::analyze, VerificationMethodKind::test);
        }
    }

    // ===============================================================
    // Deadline kept on a topic connection
    // Source: rmw/types.h (deadline), rmw/event.h
    // ===============================================================

    requirement def TopicDeadlineKept {
        doc /* No deadline is missed on a topic connection whose profile
               pins one: the publisher publishes within its deadline, and
               the subscriber receives a message within its deadline
               (rmw/types.h: the period at which messages are expected to
               be sent or received). It applies where the profile of one
               end or both pins a deadline of more than zero.
               missedDeadlines is the number of deadlines missed at the two
               ends during the observation, as a tool observes it: at the
               subscriber the time since the last message, at the publisher
               the time since the last publication, each against its pinned
               deadline. Where the middleware reports the deadline missed
               events of rmw/event.h (RMW_EVENT_REQUESTED_DEADLINE_MISSED at
               the subscriber, RMW_EVENT_OFFERED_DEADLINE_MISSED at the
               publisher) they are a second source; rmw_zenoh_cpp does not
               report them. */
        subject topic : TopicConnection;
        in attribute missedDeadlines : Natural;
        require constraint { missedDeadlines == 0 }
    }

    verification def TopicDeadlineVerification {
        doc /* Verifies TopicDeadlineKept on the running graph. Inconclusive
               when neither end pins a deadline, or when no observation of
               an end that pins one was reported. */
        subject topic : TopicConnection;
        objective {
            verify requirement deadlineKept : TopicDeadlineKept;
        }
        metadata VerificationMethod {
            kind = VerificationMethodKind::test;
        }
    }

    // ===============================================================
    // Lifecycle state of a managed node
    // Source: lifecycle_msgs/msg/State.msg, srv/GetState.srv,
    //         rcl_lifecycle/src/com_interface.c
    // ===============================================================

    enum def LifecycleStateKind {
        doc /* The states of a managed node, in the order and with the
               numbers of the constants of lifecycle_msgs/msg/State.msg:
               Unknown 0; the primary states Unconfigured 1, Inactive 2,
               Active 3, Finalized 4; the transition states Configuring 10,
               CleaningUp 11, ShuttingDown 12, Activating 13,
               Deactivating 14, ErrorProcessing 15. The states of
               LifecycleStates carry the same numbers. */
        enum Unknown;
        enum Unconfigured;
        enum Inactive;
        enum Active;
        enum Finalized;
        enum Configuring;
        enum CleaningUp;
        enum ShuttingDown;
        enum Activating;
        enum Deactivating;
        enum ErrorProcessing;
    }

    requirement def LifecycleStateHeld {
        doc /* A managed node in operation is in the state its usage
               requires, normally a primary state such as Active.
               observedState is the state the node's ~/get_state service
               returns (GetState.srv, current_state), which every managed
               node offers (rcl_lifecycle/src/com_interface.c). A node that
               failed a transition, was deactivated, or went through error
               processing is in another state. */
        subject managedNode : LifecycleNode;
        attribute requiredState : LifecycleStateKind;
        in attribute observedState : LifecycleStateKind;
        require constraint { observedState == requiredState }
    }

    verification def LifecycleStateVerification {
        doc /* Verifies LifecycleStateHeld on the running graph by calling
               the node's ~/get_state service. Inconclusive when
               requiredState is open in the model or the service did not
               answer. */
        subject managedNode : LifecycleNode;
        objective {
            verify requirement stateHeld : LifecycleStateHeld;
        }
        metadata VerificationMethod {
            kind = VerificationMethodKind::test;
        }
    }

    // ===============================================================
    // Value of a declared parameter within its range
    // Source: rcl_interfaces/msg/IntegerRange.msg, FloatingPointRange.msg,
    //         rclcpp node_parameters.cpp __check_parameter_value_in_range(),
    //         rclpy/node.py _apply_integer_range(),
    //         _apply_floating_point_range()
    // ===============================================================

    constraint def InIntegerRange {
        doc /* An integer value within an IntegerRange by the rule both
               client libraries accept, which is the rule of rclcpp
               __check_parameter_value_in_range(): either bound is
               accepted; a value below fromValue or above toValue is
               rejected; a value between them is accepted when the step is
               0 or the value lies a whole number of steps above fromValue.
               rclpy _apply_integer_range() accepts every value this rule
               accepts. It accepts more only when fromValue exceeds
               toValue, since it orders the two bounds first; rclcpp then
               accepts the two bounds alone. */
        in value : Integer;
        in range : IntegerRange;
        value == range.fromValue or value == range.toValue
        or (range.fromValue < value and value < range.toValue
            and (range.step == 0 or (value - range.fromValue) % range.step == 0))
    }

    constraint def InFloatingPointRange {
        doc /* A floating point value within a FloatingPointRange by the rule
               both client libraries accept, which is the rule of rclcpp
               __check_parameter_value_in_range(): a value equal to either
               bound is accepted; a value below fromValue or above toValue
               is rejected; a value between them is accepted when the step
               is 0 or the value equals fromValue plus the nearest whole
               number of steps. Two numbers are equal as rclcpp compares
               them: their difference is at most 100 times the machine
               epsilon of a double times the magnitude of their sum.
               rclpy _apply_floating_point_range() accepts every value this
               rule accepts. It accepts more: it orders the two bounds
               first, and it compares with a relative tolerance of 0.000001
               (Node.PARAM_REL_TOL). Rounding to the nearest step rounds a
               half away from zero, as rclcpp's std::round does. */
        in value : Real;
        in range : FloatingPointRange;
        attribute nearestStep : Real =
            range.fromValue + round((value - range.fromValue) / range.step) * range.step;
        abs(value - range.fromValue) <= 2.220446049250313E-16 * abs(value + range.fromValue) * 100.0
        or abs(value - range.toValue) <= 2.220446049250313E-16 * abs(value + range.toValue) * 100.0
        or (range.fromValue <= value and value <= range.toValue
            and (range.step == 0.0
                 or abs(value - nearestStep) <= 2.220446049250313E-16 * abs(value + nearestStep) * 100.0))
    }

    requirement def ParameterInRange {
        doc /* The value a parameter is declared with lies within the range
               its descriptor declares, by the rule both client libraries
               accept: an integer parameter against its integerRange
               (InIntegerRange), a double parameter against its
               floatingPointRange (InFloatingPointRange). declaredValue is
               the default the model gives the parameter. ROS2 rejects a
               value outside the range when the parameter is declared, so a
               node whose default is outside does not start; the
               requirement is verified on the model, before code is
               generated. It applies to an integer or double parameter
               whose descriptor declares a range of that type. */
        subject parameter : DeclaredParameter;
        in attribute declaredValue : Real;
        require constraint {
            if parameter.parameterType == ParameterTypeKind::Integer
                ? InIntegerRange(declaredValue as Integer, parameter.descriptor.integerRange)
                else InFloatingPointRange(declaredValue, parameter.descriptor.floatingPointRange)
        }
    }

    verification def ParameterRangeVerification {
        doc /* Verifies ParameterInRange on the model, before code is
               generated, from the parameter's default and its descriptor's
               range. Inconclusive when the default is open, the parameter
               is neither an integer nor a double, or the descriptor
               declares no range of the parameter's type. */
        subject parameter : DeclaredParameter;
        objective {
            verify requirement inRange : ParameterInRange;
        }
        metadata VerificationMethod {
            kind = VerificationMethodKind::analyze;
        }
    }
}
