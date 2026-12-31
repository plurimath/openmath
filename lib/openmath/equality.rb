# frozen_string_literal: true

module Openmath
  # Structural equality and alpha-equivalence of OpenMath objects.
  #
  # Structural equality compares the object tree (element names, attributes,
  # text content and ordered children) without normalization beyond what the
  # parsed model already provides — prefix choice, attribute order and
  # inter-element whitespace never reach the tree. Bound variable names are
  # significant.
  #
  # Alpha-equivalence compares objects modulo capture-avoiding renaming of
  # bound variables: OMBVAR variables of an OMBIND are replaced by de Bruijn
  # indices (the position of the binder counted from the inside), so
  # `lambda(x). x` and `lambda(y). y` are alpha-equal while free variables
  # keep their names. Shadowing binds to the nearest binder, as in the
  # lambda calculus.
  module Equality
    LEAVES = %w[OMS OMV OMI OMF OMB OMSTR OMR OMFOREIGN].freeze

    module_function

    def structural_equal?(left, right)
      tree(left, bound: nil) == tree(right, bound: nil)
    end

    def alpha_equal?(left, right)
      tree(left, bound: []) == tree(right, bound: [])
    end

    # The structural tree of +node+. When +bound+ is an Array, the tree is
    # the alpha-equivalence form: bound OMV names become [:bound, index]
    # where index counts binders from the innermost one.
    def tree(node, bound:)
      return nil if node.nil?

      name = element_name(node)
      attributes = Canonical.canonical_attributes(node)
      if LEAVES.include?(name)
        leaf_tree(node, name, attributes, bound)
      elsif name == "OMBIND"
        bind_tree(node, attributes, bound)
      else
        children = Canonical.ordered_children(node)
        foreign = Canonical.foreign_fragments(node)
        [:element, name, attributes,
         children.map { |child| tree(child, bound: bound) },
         foreign.empty? ? nil : foreign]
      end
    rescue StandardError
      [:unreadable, Canonical.xml(node)]
    end

    def element_name(node)
      node.class.mappings_for(:xml).element_name
    end

    def leaf_tree(node, name, attributes, bound)
      case name
      when "OMV"
        variable_tree(node, attributes, bound)
      when "OMS", "OMR"
        [:element, name, attributes, nil]
      when "OMFOREIGN"
        [:element, name, attributes, Array(node.notom_value)]
      else
        [:element, name, attributes, Canonical.content_text(node)]
      end
    end

    # An OMV carries its variable name in the name attribute. Under alpha
    # equivalence a bound name becomes a de Bruijn index; a free name keeps
    # its spelling. Other attributes (id) compare structurally.
    def variable_tree(node, attributes, bound)
      name = node.name.to_s
      others = attributes.reject { |key, _value| key == "name" }
      variable = if bound.nil?
                   [:free, name]
                 else
                   index = bound.rindex(name)
                   index.nil? ? [:free, name] : [:bound, bound.size - 1 - index]
                 end
      [:element, "OMV", others, variable]
    end

    # OMBIND holds a head, the OMBVAR container and one body. Its OMBVAR
    # variables are declarations: under alpha equivalence they compare only
    # in count and shape, and extend the bound-variable environment for the
    # body. The head is outside the binder's scope.
    def bind_tree(node, attributes, bound)
      children = Canonical.ordered_children(node)
      head = children[0]
      vars_container = children[1]
      body = children[2]
      extra = children.drop(3)
      declarations = vars_container ? Canonical.ordered_children(vars_container) : []
      inner = bound
      shapes = declarations.map do |declaration|
        if element_name(declaration) == "OMV"
          inner = inner + [declaration.name.to_s] if inner
          [:declared_variable, variable_shape(declaration)]
        else
          tree(declaration, bound: bound)
        end
      end
      [:element, "OMBIND", attributes,
       [
         tree(head, bound: bound),
         [:ombvar, shapes],
         tree(body, bound: inner),
         extra.map { |child| tree(child, bound: inner) },
       ]]
    end

    # A declared variable's shape: its attributes other than the bound name.
    def variable_shape(declaration)
      Canonical.canonical_attributes(declaration).reject { |key, _value| key == "name" }
    end
  end
end
