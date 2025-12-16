{-# LANGUAGE ScopedTypeVariables #-}

-- | Property-based tests for C_cap category laws
-- 
-- This module verifies:
--   1. Left identity:  id_B . f = f
--   2. Right identity: f . id_A = f
--   3. Associativity:  h . (g . f) = (h . g) . f
--   4. Cost identity:  cost(id_A) = 0
--   5. Cost homomorphism: cost(g . f) = cost(f) + cost(g)

module Main where

import Test.QuickCheck
import Ccap

-- | Generate a capability with a specific source type
capWithSource :: CapType -> Gen Capability
capWithSource src = do
  tgt  <- arbitrary
  c    <- getNonNegative <$> arbitrary
  name <- elements ["f", "g", "h"]
  return $ Capability name src tgt c

-- | Generate a composable pair (f, g) where target(f) = source(g)
composablePair :: Gen (Capability, Capability)
composablePair = do
  f <- arbitrary
  g <- capWithSource (capTarget f)
  return (f, g)

-- | Generate a composable triple (f, g, h)
composableTriple :: Gen (Capability, Capability, Capability)
composableTriple = do
  f <- arbitrary
  g <- capWithSource (capTarget f)
  h <- capWithSource (capTarget g)
  return (f, g, h)

-- -----------------------------------------------------------------------------
-- Category Law Properties
-- -----------------------------------------------------------------------------

-- | Property: Left identity law holds for all morphisms
prop_leftIdentity :: Capability -> Bool
prop_leftIdentity = checkLeftIdentity

-- | Property: Right identity law holds for all morphisms  
prop_rightIdentity :: Capability -> Bool
prop_rightIdentity = checkRightIdentity

-- | Property: Associativity holds for all composable triples
prop_associativity :: Property
prop_associativity = forAll composableTriple $ \(f, g, h) ->
  case checkAssociativity f g h of
    Just result -> result
    Nothing     -> False  -- Should not happen with composableTriple generator

-- | Property: Identity morphisms have zero cost
prop_costIdentity :: CapType -> Bool
prop_costIdentity = checkCostIdentity

-- | Property: Cost is a homomorphism (costs add under composition)
prop_costHomomorphism :: Property
prop_costHomomorphism = forAll composablePair $ \(f, g) ->
  case checkCostComposition f g of
    Just result -> result
    Nothing     -> False  -- Should not happen with composablePair generator

-- -----------------------------------------------------------------------------
-- Additional structural properties
-- -----------------------------------------------------------------------------

-- | Property: Composition preserves source
prop_composePreservesSource :: Property
prop_composePreservesSource = forAll composablePair $ \(f, g) ->
  case capCompose f g of
    Just composed -> capSource composed == capSource f
    Nothing       -> False

-- | Property: Composition preserves target
prop_composePreservesTarget :: Property
prop_composePreservesTarget = forAll composablePair $ \(f, g) ->
  case capCompose f g of
    Just composed -> capTarget composed == capTarget g
    Nothing       -> False

-- | Property: Identity is idempotent (id . id = id)
prop_identityIdempotent :: CapType -> Bool
prop_identityIdempotent t =
  let idT = capId t
  in case capCompose idT idT of
       Just composed -> capSource composed == t && 
                        capTarget composed == t && 
                        capCost composed == 0
       Nothing       -> False

-- | Property: Composition only succeeds when types align
prop_compositionTypeSafe :: Capability -> Capability -> Bool
prop_compositionTypeSafe f g =
  case capCompose f g of
    Just _  -> capTarget f == capSource g  -- Success implies types match
    Nothing -> capTarget f /= capSource g  -- Failure implies types don't match

-- -----------------------------------------------------------------------------
-- Main test runner
-- -----------------------------------------------------------------------------

main :: IO ()
main = do
  putStrLn "============================================"
  putStrLn "C_cap Category Law Verification"
  putStrLn "============================================"
  putStrLn ""
  
  putStrLn "--- Identity Laws ---"
  putStr "Left identity (id_B . f = f):       "
  quickCheck prop_leftIdentity
  
  putStr "Right identity (f . id_A = f):      "
  quickCheck prop_rightIdentity
  
  putStr "Identity idempotent (id . id = id): "
  quickCheck prop_identityIdempotent
  
  putStrLn ""
  putStrLn "--- Associativity ---"
  putStr "h . (g . f) = (h . g) . f:          "
  quickCheck prop_associativity
  
  putStrLn ""
  putStrLn "--- Cost Enrichment Laws ---"
  putStr "cost(id_A) = 0:                     "
  quickCheck prop_costIdentity
  
  putStr "cost(g . f) = cost(f) + cost(g):    "
  quickCheck prop_costHomomorphism
  
  putStrLn ""
  putStrLn "--- Structural Properties ---"
  putStr "Composition preserves source:       "
  quickCheck prop_composePreservesSource
  
  putStr "Composition preserves target:       "
  quickCheck prop_composePreservesTarget
  
  putStr "Composition is type-safe:           "
  quickCheck prop_compositionTypeSafe
  
  putStrLn ""
  putStrLn "============================================"
  putStrLn "All properties checked."
  putStrLn "============================================"
