{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
{-# LANGUAGE DataKinds #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Ccap 
  ( -- * Capability Types (Objects)
    CapType(..)
    
    -- * Morphisms (Capabilities/Tools)
  , Capability(..)
  , capId
  , capCompose
  
    -- * Cost operations
  , cost
  
    -- * Law verification
  , checkLeftIdentity
  , checkRightIdentity
  , checkAssociativity
  , checkCostIdentity
  , checkCostComposition
  
    -- * Example capabilities
  , exampleCaps
  ) where

import Test.QuickCheck (Arbitrary, arbitrary, arbitraryBoundedEnum, getNonNegative, elements)

-- | C_cap: The Capability Category
-- 
-- Objects: Capability types (Text, Image, JSON, URL, Binary, ...)
-- Morphisms: Tools with typed signatures A → B
-- Composition: Tool chaining
-- Identity: No-op transforms
-- Enrichment: Costs over (ℕ, +, 0)


-- -----------------------------------------------------------------------------
-- Objects of C_cap
-- -----------------------------------------------------------------------------

-- | Objects are capability types.
-- In a real system these would be extensible, but we enumerate core types here.
data CapType
  = Text
  | Image
  | JSON
  | URL
  | HTML
  | Binary
  | Summary
  | FilePath
  | Audio
  | Model3D
  | Bool
  deriving (Show, Eq, Ord, Enum, Bounded)

-- -----------------------------------------------------------------------------
-- Morphisms of C_cap
-- -----------------------------------------------------------------------------

-- | A Capability (morphism) from source type to target type.
-- 
-- We model this as an opaque structure with:
--   - source/target types (the objects)
--   - a name (for identification)
--   - an execution cost (for enrichment)
--   - the actual transform function
--
-- For law verification, we work with the *structure* (types + costs)
-- rather than the functions themselves, since function equality is undecidable.

data Capability = Capability
  { capName   :: String
  , capSource :: CapType
  , capTarget :: CapType
  , capCost   :: Int      -- Natural number, cost ∈ ℕ
  }
  deriving (Show, Eq)

-- | Extract the cost of a capability
cost :: Capability -> Int
cost = capCost

-- -----------------------------------------------------------------------------
-- Identity Morphisms
-- -----------------------------------------------------------------------------

-- | Identity morphism for a given object.
-- id_A : A → A with cost 0
capId :: CapType -> Capability
capId t = Capability
  { capName   = "id_" ++ show t
  , capSource = t
  , capTarget = t
  , capCost   = 0
  }

-- -----------------------------------------------------------------------------
-- Composition
-- -----------------------------------------------------------------------------

-- | Compose two capabilities: g ∘ f
-- 
-- Given f : A → B and g : B → C, produces (g ∘ f) : A → C
-- 
-- Returns Nothing if the types don't match (f's target ≠ g's source)
-- This enforces categorical well-formedness.
capCompose :: Capability -> Capability -> Maybe Capability
capCompose f g
  | capTarget f == capSource g = Just Capability
      { capName   = capName g ++ " . " ++ capName f
      , capSource = capSource f
      , capTarget = capTarget g
      , capCost   = capCost f + capCost g  -- Cost enrichment: costs add
      }
  | otherwise = Nothing

-- -----------------------------------------------------------------------------
-- Category Law Verification
-- -----------------------------------------------------------------------------

-- For law verification, two morphisms are "equal" if they have:
--   - Same source
--   - Same target  
--   - Same cost
-- (We ignore names since those are just labels)

capStructuralEq :: Capability -> Capability -> Bool
capStructuralEq c1 c2 = 
  capSource c1 == capSource c2 &&
  capTarget c1 == capTarget c2 &&
  capCost c1   == capCost c2

-- | Left identity law: id_B ∘ f = f
-- For f : A → B
checkLeftIdentity :: Capability -> Bool
checkLeftIdentity f =
  let idB = capId (capTarget f)
  in case capCompose f idB of
       Just composed -> capStructuralEq composed f
       Nothing       -> False  -- Should never happen for well-formed id

-- | Right identity law: f ∘ id_A = f
-- For f : A → B
checkRightIdentity :: Capability -> Bool
checkRightIdentity f =
  let idA = capId (capSource f)
  in case capCompose idA f of
       Just composed -> capStructuralEq composed f
       Nothing       -> False  -- Should never happen for well-formed id

-- | Associativity law: h ∘ (g ∘ f) = (h ∘ g) ∘ f
-- For composable f : A → B, g : B → C, h : C → D
checkAssociativity :: Capability -> Capability -> Capability -> Maybe Bool
checkAssociativity f g h = do
  -- First check if composition is valid
  gf  <- capCompose f g      -- g ∘ f : A → C
  hg  <- capCompose g h      -- h ∘ g : B → D
  hgf_left  <- capCompose gf h   -- h ∘ (g ∘ f) : A → D
  hgf_right <- capCompose f hg   -- (h ∘ g) ∘ f : A → D
  return $ capStructuralEq hgf_left hgf_right

-- | Cost identity law: cost(id_A) = 0
checkCostIdentity :: CapType -> Bool
checkCostIdentity t = capCost (capId t) == 0

-- | Cost composition law: cost(g ∘ f) = cost(f) + cost(g)
checkCostComposition :: Capability -> Capability -> Maybe Bool
checkCostComposition f g = do
  composed <- capCompose f g
  return $ capCost composed == capCost f + capCost g

-- -----------------------------------------------------------------------------
-- Example Capabilities
-- -----------------------------------------------------------------------------

-- | Some example capabilities from the DCAP domain
exampleCaps :: [Capability]
exampleCaps =
  [ Capability "summarize_text" Text Summary 5
  , Capability "remove_background" Image Image 10
  , Capability "url_to_html" URL HTML 3
  , Capability "html_to_text" HTML Text 2
  , Capability "text_to_json" Text JSON 4
  , Capability "parse_url" Text URL 1
  , Capability "json_to_text" JSON Text 1
  ]

-- -----------------------------------------------------------------------------
-- QuickCheck instances
-- -----------------------------------------------------------------------------

instance Arbitrary CapType where
  arbitrary = arbitraryBoundedEnum

instance Arbitrary Capability where
  arbitrary = do
    src  <- arbitrary
    tgt  <- arbitrary
    c    <- getNonNegative <$> arbitrary
    name <- elements ["f", "g", "h", "tool", "cap"]
    return $ Capability name src tgt c